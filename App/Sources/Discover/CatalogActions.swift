// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import CatalogKitApple
import Foundation
import ModelViewer
import ProjectFormat
import ProjectStore

/// Getting a catalogue model onto the plate or into Projects. Files come straight from the
/// item's source to the device (never through a Thingforge server, D-24), are checked against
/// the source's checksum when it gives one, and zip archives are unpacked; a downloaded file in
/// inches is scaled to millimeters on import.
enum CatalogActions {
    enum ActionError: LocalizedError {
        case nothingToOpen
        case download(String)
        case checksumMismatch(String)

        var errorDescription: String? {
            switch self {
            case .nothingToOpen: String(localized: "This model has no file Thingforge can open. Open its page instead.")
            case .download(let reason): String(localized: "Couldn't download the file: \(reason)")
            case .checksumMismatch(let name): String(localized: "\(name) didn't arrive as the source published it, so Thingforge didn't keep it. Try again.")
            }
        }
    }

    /// The mesh of a built shape, centered on its bounds as the plate expects.
    static func objects(for recipe: ShapeRecipe, values: ShapeRecipe.Values, name: String) -> [ImportedObject] {
        let shape = recipe.mesh(values)
        let height = recipe.dimensions(values).z
        let positions = shape.positions.map { SIMD3<Float>(Float($0.x), Float($0.y), Float($0.z - height / 2)) }
        let indices = shape.faces.flatMap { [UInt32($0.x), UInt32($0.y), UInt32($0.z)] }
        return [ImportedObject(name: name, mesh: TriangleMesh(positions: positions, indices: indices))]
    }

    /// Downloads `file` from its source (through the provider, which adds the person's sign-in
    /// when a site needs it) into a fresh temporary folder; returns the local copy.
    static func download(_ file: CatalogFile, of item: CatalogItem, catalog: Catalog) async throws -> URL {
        guard let provider = catalog.provider(for: item.source) ?? catalog.provider(for: .featured) else { throw ActionError.nothingToOpen }
        let target = try await provider.download(file, of: item)
        var request = URLRequest(url: target.url)
        for (field, value) in target.headers { request.setValue(value, forHTTPHeaderField: field) }
        let (temporary, response) = try await URLSession.shared.download(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ActionError.download(HTTPURLResponse.localizedString(forStatusCode: http.statusCode))
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("catalog-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The source's own file name, so the project matches what the creator published.
        let original = file.url.lastPathComponent
        let name = original.lowercased().hasSuffix(".\(file.format)") ? original : "\(file.name).\(file.format)"
        let local = folder.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
        try FileManager.default.moveItem(at: temporary, to: local)
        if let checksum = file.checksum, try !checksum.matches(fileAt: local) {
            try? FileManager.default.removeItem(at: folder)
            throw ActionError.checksumMismatch(file.name)
        }
        return local
    }

    /// The files a download gives: itself, or what a zip archive holds (models first, then
    /// STEP, G-code and guides), unpacked beside it.
    static func contents(of local: URL, file: CatalogFile) throws -> UnpackedArchive {
        guard file.isArchive else {
            let readable = MeshImport.supportedExtensions.contains(local.pathExtension.lowercased())
            return UnpackedArchive(models: readable ? [local] : [], others: readable ? [] : [local])
        }
        let folder = local.deletingLastPathComponent().appendingPathComponent("unpacked", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try ArchiveImport.unpack(local, into: folder)
    }

    /// The file read into plate objects, in millimeters.
    static func objects(from local: URL, units: LengthUnit) async throws -> [ImportedObject] {
        try await Task.detached(priority: .userInitiated) {
            let objects = try MeshImport.read(contentsOf: local)
            let scale = Float(units.millimeters)
            guard scale != 1 else { return objects }
            return objects.map { object in
                var object = object
                object.mesh = TriangleMesh(positions: object.mesh.positions.map { $0 * scale }, indices: object.mesh.indices)
                object.placement = object.placement.map { $0 * Double(scale) }
                return object
            }
        }.value
    }

    /// Files a model into a new project named after it, with its source, creator and licence
    /// in `forge.json` (D-33), the same way the share sheet does.
    static func addToProjects(_ item: CatalogItem, files: [(name: String, data: URL, source: URL?)]) async throws -> ShareImportResult {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("catalog-inbox-\(UUID().uuidString)", isDirectory: true)
        let inbox = ShareInbox(root: root)
        let folder = try inbox.newRequestFolder()
        let filesFolder = folder.appendingPathComponent(ShareInbox.filesFolder, isDirectory: true)
        try FileManager.default.createDirectory(at: filesFolder, withIntermediateDirectories: true)
        var shared: [ShareRequest.SharedFile] = []
        var taken = Set<String>()
        for file in files {
            let name = uniqueName(file.name, taken: &taken)
            try FileManager.default.copyItem(at: file.data, to: filesFolder.appendingPathComponent(name))
            shared.append(.init(name: name, url: file.source))
        }
        let request = ShareRequest(files: shared, pageURL: item.pageURL, title: item.title, author: item.creator?.name,
                                   license: item.license.isKnown ? item.license.id : item.license.name,
                                   target: .newProject(name: item.title))
        defer { try? FileManager.default.removeItem(at: root) }
        let result = try await inbox.file(request, from: folder, into: SharedImports.currentLocation)
        NotificationCenter.default.post(name: SharedImports.didFile, object: nil)
        return result
    }

    /// `name`, or "name 2", "name 3"… when two files (say, from two archives) share it.
    static func uniqueName(_ name: String, taken: inout Set<String>) -> String {
        let stem = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
        var candidate = name, n = 2
        while taken.contains(candidate.lowercased()) {
            candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            n += 1
        }
        taken.insert(candidate.lowercased())
        return candidate
    }
}
