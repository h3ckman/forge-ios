// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ImageIO
import ModelViewer
import Observation
import PrinterKit
import Sampo3DFormats
import Sampo3DGeometry
import UniformTypeIdentifiers
import simd

/// A plate kept when it was closed with unsaved changes: what *Continue* in Library shows
/// and reopens. Stored as `plate.json` beside the plate's 3MF and a thumbnail.
struct KeptPlate: Codable, Identifiable, Hashable, Sendable {
    /// One object's place on the plate, exactly as the editor had it.
    struct Placement: Codable, Hashable, Sendable {
        var id: UUID
        var name: String
        /// Millimeters: the center of the mesh's bounds on the plate.
        var position: [Double]
        /// A unit quaternion: `ix`, `iy`, `iz`, `r`.
        var rotation: [Double]
        var scale: [Double]
    }

    var version = 1
    var id: UUID
    var title: String
    var kept: Date
    var objectCount: Int
    /// The saved printer the plate was for, if any (PrinterKit), and its name at the time.
    var printerID: UUID?
    var printerName: String?
    /// The slicer's printer that the saved one stood for; nil in an older record, with no saved
    /// printer, and when the slicer couldn't tell.
    var printerProfile: String?
    var machine: ModelViewer.MachineDefinition
    /// The id of the slicer the profiles are of; nil in an older record, whose slicer was the
    /// default one, and with no `profiles`.
    var slicer: String?
    /// The engine's printer, process and filament profiles, as far as they were chosen.
    var profiles: ProfilePicks?
    /// What the plate was to be printed in ("PETG"); nil in an older record.
    var material: String?
    var settings: CommonSettings
    /// In the same order as the 3MF's build items.
    var objects: [Placement]
}

enum KeptPlateError: LocalizedError {
    case damaged
    /// An object's place on the plate isn't a number, so the 3MF can't hold it.
    case unplaceable(String)

    var errorDescription: String? {
        switch self {
        case .damaged: String(localized: "This kept plate can't be opened: its files are damaged.")
        case .unplaceable(let name): String(localized: "This plate can't be kept: \(name) has a place on the plate that isn't a number.")
        }
    }
}

/// Plates kept from closing, newest first, in the app's own
/// `Application Support/Plates/<id>/` (never in the person's projects, forge D-12): each a
/// 3MF with every object's transform (written by Sampo3DFormats), a `plate.json` with the printer and slice
/// settings, and a thumbnail. Restoring opens the plate exactly as it was kept.
@MainActor @Observable
final class KeptPlates {
    static let shared = KeptPlates(folder: URL.applicationSupportDirectory.appending(path: "Plates", directoryHint: .isDirectory))

    nonisolated static let modelFile = "plate.3mf"
    nonisolated static let recordFile = "plate.json"
    nonisolated static let thumbnailFile = "thumbnail.png"

    let folder: URL
    /// Newest first.
    private(set) var plates: [KeptPlate] = []

    init(folder: URL) {
        self.folder = folder
        reload()
    }

    /// Reads every kept plate's `plate.json`; a folder without a readable one is skipped.
    func reload() {
        let fm = FileManager.default
        let folders = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        plates = folders.compactMap { dir in
            guard let data = try? Data(contentsOf: dir.appending(path: Self.recordFile)) else { return nil }
            return try? Self.decoder.decode(KeptPlate.self, from: data)
        }
        .sorted { $0.kept > $1.kept }
    }

    func directory(for plate: KeptPlate) -> URL { folder.appending(path: plate.id.uuidString, directoryHint: .isDirectory) }
    func thumbnail(for plate: KeptPlate) -> URL { directory(for: plate).appending(path: Self.thumbnailFile) }

    // MARK: Keep

    /// Writes the plate, its printer and its settings; a plate reopened from a kept one
    /// replaces it. The plate as it was when this began then counts as saved.
    @discardableResult
    func keep(_ model: WorkspaceModel, at date: Date = .now) async throws -> KeptPlate {
        let plate = model.editor.plate
        let state = model.stateToSave
        let record = KeptPlate(
            id: model.keptID ?? UUID(), title: model.title,
            // Whole seconds, as plate.json's ISO 8601 dates keep them.
            kept: Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down)), objectCount: plate.objects.count,
            printerID: model.printer?.id, printerName: model.printer?.name,
            printerProfile: model.printerProfileToKeep, machine: plate.machine,
            slicer: model.slicerToKeep, profiles: model.picksToKeep, material: model.material, settings: model.settings,
            objects: plate.objects.map { object in
                let t = object.transform
                return KeptPlate.Placement(
                    id: object.id, name: object.name,
                    position: [t.position.x, t.position.y, t.position.z],
                    rotation: [t.rotation.imag.x, t.rotation.imag.y, t.rotation.imag.z, t.rotation.real],
                    scale: [t.scale.x, t.scale.y, t.scale.z])
            })
        let destination = directory(for: record)
        let application = ScanModelSession.applicationName
        try await Task.detached(priority: .userInitiated) {
            try Self.write(record, plate: plate, application: application, to: destination)
        }.value
        model.keptID = record.id
        model.markSaved(state)
        plates.removeAll { $0.id == record.id }
        plates.insert(record, at: plates.firstIndex { $0.kept <= record.kept } ?? plates.endIndex)
        return record
    }

    /// Builds the folder beside the old one and swaps it in, so a kept plate is never half written.
    nonisolated static func write(_ record: KeptPlate, plate: Plate, application: String, to destination: URL) throws {
        let fm = FileManager.default
        let parent = destination.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        let staging = parent.appending(path: ".\(record.id.uuidString)-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        let thumbnail = png(of: plate)
        let objects = try plate.objects.map { object in
            guard let transform = ThreeMFTransform(values: threeMFTransform(object.transform.matrix)) else {
                throw KeptPlateError.unplaceable(object.name)
            }
            return ThreeMFObject(name: object.name, mesh: viewportMesh(object.mesh), transform: transform)
        }
        let provenance = MeshRecipe.Provenance(title: record.title, application: application, created: record.kept,
                                               source: String(localized: "A plate kept in Thingforge"))
        try ThreeMFPackage(objects: objects, metadata: .provenance(provenance), thumbnail: thumbnail).data()
            .write(to: staging.appending(path: modelFile))
        try encoder.encode(record).write(to: staging.appending(path: recordFile))
        if let thumbnail { try thumbnail.write(to: staging.appending(path: thumbnailFile)) }

        if fm.fileExists(atPath: destination.path) {
            _ = try fm.replaceItemAt(destination, withItemAt: staging)
        } else {
            try fm.moveItem(at: staging, to: destination)
        }
    }

    // MARK: Restore and discard

    /// The plate as it was kept: its objects where they were, its printer, profiles and settings.
    func restore(_ plate: KeptPlate, printers: PrinterLibrary = .shared, slicers: [any PlateSlicing] = SlicerEngines.all,
                 activity: SliceActivity = SliceActivity()) async throws -> WorkspaceModel {
        let file = directory(for: plate).appending(path: Self.modelFile)
        let placed = try await Task.detached(priority: .userInitiated) {
            try MeshImport.placedObjects(in3MF: try Data(contentsOf: file), name: plate.title)
        }.value
        guard placed.count == plate.objects.count else { throw KeptPlateError.damaged }
        var objects: [PlateObject] = []
        for (object, placement) in zip(placed, plate.objects) {
            let p = placement.position, r = placement.rotation, s = placement.scale
            guard p.count == 3, r.count == 4, s.count == 3 else { throw KeptPlateError.damaged }
            let transform = ObjectTransform(position: [p[0], p[1], p[2]], rotation: simd_quatd(ix: r[0], iy: r[1], iz: r[2], r: r[3]),
                                            scale: [s[0], s[1], s[2]])
            objects.append(PlateObject(id: placement.id, name: placement.name, mesh: object.mesh, transform: transform))
        }
        let record = printers.records.first { $0.id == plate.printerID }
        let model = WorkspaceModel(title: plate.title, plate: Plate(machine: plate.machine, objects: objects),
                                   slicers: slicers, printer: record, printers: printers,
                                   defaultMaterial: plate.material ?? WorkspaceModel.defaultMaterial, activity: activity)
        // Kept before anything was chosen, it starts as a new plate does.
        if plate.slicer != nil || plate.profiles != nil { model.reopen(withSlicer: plate.slicer) }
        model.restoredPicks = plate.profiles
        model.restoredPrinterProfile = plate.printerProfile
        model.settings = plate.settings
        model.keptID = plate.id
        model.markClean()
        return model
    }

    /// Deletes a kept plate's files.
    func discard(_ plate: KeptPlate) {
        try? FileManager.default.removeItem(at: directory(for: plate))
        plates.removeAll { $0.id == plate.id }
    }

    // MARK: Files

    nonisolated static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    nonisolated static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    /// An object's mesh for the 3MF, without the triangles that use a corner twice. Those have
    /// no area, so the plate looks and slices the same; an imported STL can hold them once its
    /// corners are shared, and Sampo3D's 3MF writer refuses them.
    nonisolated static func viewportMesh(_ mesh: TriangleMesh) -> ViewportMesh {
        let i = mesh.indices
        let kept = stride(from: 0, to: i.count - 2, by: 3).filter { t in
            i[t] != i[t + 1] && i[t + 1] != i[t + 2] && i[t] != i[t + 2]
        }
        let indices = kept.count * 3 == i.count ? i : kept.flatMap { [i[$0], i[$0 + 1], i[$0 + 2]] }
        return ViewportMesh(parts: [ViewportMesh.Part(positions: mesh.positions, indices: indices)], format: .threeMF)
    }

    /// 3MF's row-major 4×3 with points as row vectors: the columns of a column-vector matrix.
    nonisolated static func threeMFTransform(_ m: simd_double4x4) -> [Double] {
        [m.columns.0.x, m.columns.0.y, m.columns.0.z,
         m.columns.1.x, m.columns.1.y, m.columns.1.z,
         m.columns.2.x, m.columns.2.y, m.columns.2.z,
         m.columns.3.x, m.columns.3.y, m.columns.3.z]
    }

    /// The whole plate drawn from the canvas's usual angle, on a transparent ground.
    nonisolated static func png(of plate: Plate, pixels: Int = 256) -> Data? {
        let placed = plate.objects.map { PreviewMesh.reduce($0.mesh, maxTriangles: 40_000 / max(plate.objects.count, 1)).transformed(by: $0.transform.matrix) }
        guard !placed.isEmpty, let image = ModelSnapshot.render(TriangleMesh.merged(placed), pixels: pixels) else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
