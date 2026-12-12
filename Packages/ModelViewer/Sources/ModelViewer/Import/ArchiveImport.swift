// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// A zip archive from a catalogue, unpacked: the models Thingforge can open, the other files
/// worth keeping in a project (STEP, G-code, guides), each written once into a folder.
public struct UnpackedArchive: Sendable, Equatable {
    /// Files `MeshImport` reads (STL, 3MF, OBJ), in the archive's order.
    public var models: [URL]
    /// The rest worth keeping: STEP, G-code, documents.
    public var others: [URL]

    public var all: [URL] { models + others }

    public init(models: [URL], others: [URL]) {
        self.models = models
        self.others = others
    }
}

public enum ArchiveImport {
    /// What gets unpacked, by extension; everything else (images, nested archives, system
    /// files) stays inside.
    public static let keptExtensions: Set<String> = Set(MeshImport.supportedExtensions)
        .union(["step", "stp", "gcode", "pdf", "txt", "md", "rtf"])
    /// Any one file, and all of them together, as the archive declares them. Bigger answers
    /// are refused before anything is inflated, so a hostile archive can't fill the device.
    public static let maxFileBytes = 512 << 20
    public static let maxTotalBytes = 2 << 30

    public enum ArchiveError: Error, Equatable, LocalizedError {
        case notAnArchive
        case tooBig
        case nothingToUse

        public var errorDescription: String? {
            switch self {
            case .notAnArchive: "The download isn't a zip archive Thingforge can read."
            case .tooBig: "The archive unpacks to more than Thingforge will put on this device."
            case .nothingToUse: "The archive has no model files Thingforge can use."
            }
        }
    }

    /// Unpacks `zip` into `folder` (which must exist). File names lose their folders, so
    /// nothing is written outside `folder`; two files with one name get " 2", " 3"….
    public static func unpack(_ zip: URL, into folder: URL) throws -> UnpackedArchive {
        let reader: ZipReader
        do {
            reader = try ZipReader(Data(contentsOf: zip, options: .mappedIfSafe))
        } catch is MeshImportError {
            throw ArchiveError.notAnArchive
        }
        let wanted = reader.entries.values
            .filter { usable($0.name) }
            .sorted { $0.localHeaderOffset < $1.localHeaderOffset }
        guard wanted.allSatisfy({ $0.size <= maxFileBytes }), wanted.reduce(0, { $0 + $1.size }) <= maxTotalBytes else {
            throw ArchiveError.tooBig
        }
        var unpacked = UnpackedArchive(models: [], others: [])
        var taken = Set<String>()
        for entry in wanted {
            let name = uniqueName(for: entry.name, taken: &taken)
            let target = folder.appendingPathComponent(name)
            try reader.contents(of: entry).write(to: target)
            if MeshImport.supportedExtensions.contains(target.pathExtension.lowercased()) {
                unpacked.models.append(target)
            } else {
                unpacked.others.append(target)
            }
        }
        guard !unpacked.models.isEmpty || unpacked.others.contains(where: { ["step", "stp", "gcode"].contains($0.pathExtension.lowercased()) }) else {
            throw ArchiveError.nothingToUse
        }
        return unpacked
    }

    /// A file worth unpacking: kept kind, not a folder, not macOS's resource forks or a
    /// hidden file.
    static func usable(_ path: String) -> Bool {
        guard !path.hasSuffix("/") else { return false }
        let parts = path.split(separator: "/")
        guard let last = parts.last, !parts.contains(where: { $0.hasPrefix(".") || $0 == "__MACOSX" }) else { return false }
        return keptExtensions.contains((String(last) as NSString).pathExtension.lowercased())
    }

    static func uniqueName(for path: String, taken: inout Set<String>) -> String {
        let last = String(path.split(separator: "/").last ?? "file")
        let stem = (last as NSString).deletingPathExtension
        let ext = (last as NSString).pathExtension
        var name = last
        var n = 2
        while taken.contains(name.lowercased()) {
            name = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            n += 1
        }
        taken.insert(name.lowercased())
        return name
    }
}
