// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import ProjectFormat
import ProjectStore

/// Get Info's Information rows as values (Files' Get Info): kind, what a folder or project
/// holds, size, dates, where it is, whether it's on this device, and what the slicer wrote into
/// G-code. Built from the item, its details and metadata, so the rows are tested apart from
/// the view.
struct LibraryInfoFacts: Equatable {
    struct Fact: Equatable, Identifiable {
        /// A stable key for tests and ids: `kind`, `size`, `print-time`….
        let id: String
        let label: LocalizedStringResource
        let value: String
        /// Waiting for the G-code's metadata: drawn redacted, so the rows don't jump.
        var isPending = false

        static func == (lhs: Fact, rhs: Fact) -> Bool {
            lhs.id == rhs.id && lhs.value == rhs.value && lhs.isPending == rhs.isPending
        }
    }

    /// What the slicer wrote, for a G-code file: still reading, or read (nil when it can't be).
    enum Metadata: Equatable {
        case reading
        case read(GCodeDocument.Metadata?)
    }

    let facts: [Fact]

    init(item: LibraryItem, details: ProjectDetails?, metadata: Metadata?, place: String, timeZone: TimeZone) {
        let dateStyle = Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: timeZone)
        var facts: [Fact] = [Fact(id: "kind", label: LocalizedStringResource("Kind", table: "Library", comment: "Get Info: what the item is"),
                                  value: Self.kind(of: item))]
        switch item {
        case .folder(let group):
            let count = group.groups.count + group.projects.count + group.files.count
            facts.append(Fact(id: "contains", label: LocalizedStringResource("Contains", table: "Library", comment: "Get Info: a folder's item count"),
                              value: count == 1
                                ? String(localized: "1 item", table: "Library", comment: "Get Info: a folder holding one item")
                                : String(localized: "\(count) items", table: "Library", comment: "Get Info: a folder's item count")))
        case .project(let project):
            facts.append(Fact(id: "models", label: LocalizedStringResource("Models", table: "Library", comment: "Get Info: a project's model count"),
                              value: project.modelCount.formatted()))
            facts.append(Fact(id: "gcode", label: LocalizedStringResource("G-code", table: "Library", comment: "Get Info: a project's G-code count"),
                              value: project.gcodeCount.formatted()))
        case .file:
            break
        }
        if case .folder = item {} else if let size = item.size, size > 0 {
            facts.append(Fact(id: "size", label: LocalizedStringResource("Size", table: "Library", comment: "Get Info: bytes on disk"),
                              value: size.formatted(.byteCount(style: .file))))
        }
        if let created = details?.created {
            facts.append(Fact(id: "created", label: LocalizedStringResource("Created", table: "Library", comment: "Get Info: when the project was made"),
                              value: created.formatted(dateStyle)))
        }
        if let modified = item.modified {
            facts.append(Fact(id: "modified", label: LocalizedStringResource("Modified", table: "Library", comment: "Get Info: when it last changed"),
                              value: modified.formatted(dateStyle)))
        }
        facts.append(Fact(id: "where", label: LocalizedStringResource("Where", table: "Library", comment: "Get Info: the folders it's in"),
                          value: place))
        if case .file(let file, _) = item {
            facts.append(Fact(id: "on-device", label: LocalizedStringResource("On This Device", table: "Library", comment: "Get Info: whether the file is downloaded"),
                              value: file.isInCloudOnly
                                ? String(localized: "No, in iCloud", table: "Library", comment: "Get Info: the file is only in iCloud")
                                : String(localized: "Yes", table: "Library", comment: "Get Info: the file is on this device")))
            if file.kind == .gcode, let metadata { facts += Self.gcodeFacts(metadata) }
        }
        self.facts = facts
    }

    /// "G-code", "STL Model", "USDZ Scan", "STEP File", "Project", "Folder".
    static func kind(of item: LibraryItem) -> String {
        switch item {
        case .folder: return String(localized: "Folder", table: "Library", comment: "Get Info: the kind of a folder")
        case .project: return String(localized: "Project", table: "Library", comment: "Get Info: the kind of a project")
        case .file(let file, _):
            let ext = file.url.pathExtension.uppercased()
            if file.kind == .gcode { return String(localized: "G-code", table: "Library", comment: "Get Info: the kind of a G-code file") }
            if file.isUSDZ || file.folder.hasPrefix(ProjectLayout.capturesFolder) {
                return String(localized: "\(ext) Scan", table: "Library", comment: "Get Info: the kind of a scan, after its extension")
            }
            if file.opensOnPlate { return String(localized: "\(ext) Model", table: "Library", comment: "Get Info: the kind of a model, after its extension") }
            return String(localized: "\(ext) File", table: "Library", comment: "Get Info: the kind of another file, after its extension")
        }
    }

    /// "iCloud Drive › 3d Printing › Minis": the location, then the folders down to the item's.
    static func place(of url: URL, in folder: LibraryFolder?, folderPlace: String?) -> String {
        guard let folder, let folderPlace else { return url.deletingLastPathComponent().lastPathComponent }
        let base = LibraryFolder.path(of: folder.url)
        let parent = LibraryFolder.path(of: url.deletingLastPathComponent())
        let inner = parent.count > base.count ? parent.dropFirst(base.count).split(separator: "/").map(String.init) : []
        return ([folderPlace, folder.name] + inner).joined(separator: " › ")
    }

    private static func gcodeFacts(_ metadata: Metadata) -> [Fact] {
        let printTime = LocalizedStringResource("Print Time", table: "Library", comment: "Get Info: the slicer's estimate")
        let filament = LocalizedStringResource("Filament", table: "Library", comment: "Get Info: filament weight")
        let layer = LocalizedStringResource("Layer Height", table: "Library", comment: "Get Info: the G-code's layer height")
        guard case .read(let read) = metadata else {
            return [Fact(id: "print-time", label: printTime, value: "—", isPending: true),
                    Fact(id: "filament", label: filament, value: "—", isPending: true),
                    Fact(id: "layer-height", label: layer, value: "—", isPending: true)]
        }
        guard let read else { return [] }
        var facts: [Fact] = []
        if let duration = read.estimatedDuration {
            facts.append(Fact(id: "print-time", label: printTime,
                              value: duration.formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2))))
        }
        if let grams = read.filamentGrams {
            facts.append(Fact(id: "filament", label: filament, value: grams.formatted(.number.precision(.fractionLength(grams < 10 ? 1 : 0))) + " g"))
        }
        if let height = read.layerHeight {
            facts.append(Fact(id: "layer-height", label: layer, value: height.formatted(.number.precision(.fractionLength(2))) + " mm"))
        }
        return facts
    }
}
