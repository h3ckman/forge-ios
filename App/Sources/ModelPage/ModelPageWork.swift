// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import ModelViewer
import Observation
import ProjectFormat
import ProjectStore
import Sampo3DGeometry
import UIKit

/// What a model's page does: Print… (download, unpack, then the plate), Download (file the model
/// into a new project with its source, creator and license), an Original's sizes, the 3D viewer's
/// model, and the still render the pictures fall back to. Print and Download work as today's
/// page does (`CatalogItemView`, which keeps its own copy until the overhaul's switch goes).
@MainActor @Observable
final class ModelPageWork {
    enum Work: Equatable {
        /// Print…, for one of the files (nil for an Original, which is built, not downloaded).
        case printing(URL?)
        case downloading
    }

    /// Why Print… or Download didn't finish, in today's words.
    struct Problem: LocalizedError, Equatable {
        let reason: String

        var errorDescription: String? {
            String(localized: "Couldn't Open the Model", table: "Discover", comment: "Model page: the alert's title when Print… or Download fails")
        }
        var failureReason: String? { reason }
    }

    /// The project Download filed the model into.
    struct Added: Equatable {
        var project: URL
        var name: String
    }

    enum DeviceRender {
        case none, rendering, ready(UIImage), failed
    }

    private(set) var working: Work?
    var problem: Problem?
    private(set) var added: Added?
    /// An Original's sizes, millimeters by its generator's setting id.
    var values: [String: Double] = [:]
    /// An Original's size at `values`, from its last build.
    private(set) var builtSize: Dimensions?
    private(set) var deviceRender: DeviceRender = .none
    /// The model files this page downloaded, by the catalog file they came from.
    private(set) var downloads: [URL: [URL]] = [:]
    @ObservationIgnored private let thumbnails: LibraryThumbnails

    init(thumbnails: LibraryThumbnails = .shared) {
        self.thumbnails = thumbnails
    }

    /// Whether the problem alert shows; the alert's binding clears the problem when it closes.
    var showsProblem: Bool {
        get { problem != nil }
        set { if !newValue { problem = nil } }
    }

    /// One of an Original's sizes, for `NumberEntry`'s binding: `$work[value: name, default: d]`
    /// through `@Bindable`, so the binding is the model's own rather than one built from a getter and a setter.
    subscript(value name: String, default fallback: Double) -> Double {
        get { values[name] ?? fallback }
        set { values[name] = newValue }
    }

    var isWorking: Bool { working != nil }

    /// A render made on this device is ready or coming, so the pictures show it before art.
    func hasDeviceRender(_ subject: ModelPageSubject) -> Bool {
        if case .failed = deviceRender { return false }
        if let file = subject.file { return file.kind == .model }
        return subject.item.flatMap(BuiltOriginal.init) != nil || !downloads.isEmpty
    }

    // MARK: Print… and Download

    /// Print…: the model on a new plate. An Original is built at the chosen sizes; anything else
    /// is downloaded from its source, unpacked, and read in millimeters.
    func open(_ file: CatalogFile?, of item: CatalogItem, catalog: Catalog, workspace: OpenWorkspaceAction) async {
        if let original = BuiltOriginal(item) {
            working = .printing(nil)
            defer { working = nil }
            do {
                workspace.with(try await original.objects(values, name: item.title), title: item.title)
            } catch {
                problem = Problem(reason: error.localizedDescription)
            }
            return
        }
        guard let file else { problem = Problem(reason: CatalogActions.ActionError.nothingToOpen.localizedDescription); return }
        working = .printing(file.url)
        defer { working = nil }
        do {
            let objects = try await objects(of: file, item: item, catalog: catalog)
            workspace.with(objects, title: item.title)
        } catch {
            problem = Problem(reason: error.localizedDescription)
        }
    }

    /// Download: the model into a new project named after it, with its source, creator and
    /// license (D-33), as today's Add to Library did.
    func addToProjects(_ item: CatalogItem, catalog: Catalog) async {
        working = .downloading
        defer { working = nil }
        do {
            var files: [(name: String, data: URL, source: URL?)] = []
            if let original = BuiltOriginal(item) {
                let temp = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).stl")
                try await original.build(values).mesh.stlData(header: "Thingforge Originals").write(to: temp)
                files.append(("\(item.title).stl", temp, nil))
            } else {
                for file in item.files {
                    let local = try await CatalogActions.download(file, of: item, catalog: catalog)
                    let contents = try CatalogActions.contents(of: local, file: file)
                    if !contents.models.isEmpty { downloads[file.url] = contents.models }
                    for unpacked in contents.all {
                        files.append((unpacked.lastPathComponent, unpacked, file.url))
                    }
                }
            }
            let result = try await CatalogActions.addToProjects(item, files: files)
            added = Added(project: result.project, name: result.projectName)
        } catch {
            problem = Problem(reason: error.localizedDescription)
        }
    }

    /// A file's models as plate objects, from this page's own download when it has one.
    private func objects(of file: CatalogFile, item: CatalogItem, catalog: Catalog) async throws -> [ImportedObject] {
        var models = downloads[file.url] ?? []
        if models.isEmpty {
            let local = try await CatalogActions.download(file, of: item, catalog: catalog)
            models = try CatalogActions.contents(of: local, file: file).models
            guard !models.isEmpty else { throw CatalogActions.ActionError.nothingToOpen }
            downloads[file.url] = models
        }
        var objects: [ImportedObject] = []
        for model in models { objects += try await CatalogActions.objects(from: model, units: file.units) }
        return objects
    }

    // MARK: View in 3D

    /// What View in 3D shows for a catalog's model: an Original at its sizes, or `file`
    /// (the first one when nil), downloaded from its source.
    func viewerModel(_ file: CatalogFile?, of item: CatalogItem, catalog: Catalog) async throws -> PreviewModel {
        if let original = BuiltOriginal(item) {
            return await Self.previewModel(try await original.objects(values, name: item.title))
        }
        guard let file = file ?? item.files.first(where: { !$0.isArchive }) ?? item.files.first else {
            throw CatalogActions.ActionError.nothingToOpen
        }
        return await Self.previewModel(try await objects(of: file, item: item, catalog: catalog))
    }

    /// Objects merged into one mesh for looking at, reduced like Quick Look's preview, off the
    /// main actor (SWIFT-3).
    nonisolated static func previewModel(_ objects: [ImportedObject]) async -> PreviewModel {
        await Task.detached(priority: .userInitiated) {
            let placed = objects.map { object in
                guard let offset = object.placement else { return object.mesh }
                let shift = SIMD3<Float>(offset)
                return TriangleMesh(positions: object.mesh.positions.map { $0 + shift }, indices: object.mesh.indices)
            }
            let merged = TriangleMesh.merged(placed)
            let reduced = PreviewMesh.reduce(merged, maxTriangles: 400_000).centered().mesh
            return PreviewModel(mesh: reduced, size: merged.bounds.size, fileTriangleCount: merged.triangleCount,
                                objectCount: objects.count)
        }.value
    }

    // MARK: The render on this device

    /// A still of the model for the pictures, when there's a model to draw: a Library file (the
    /// same render as Library's cards), an Original at its sizes, or a file this page downloaded.
    func renderOnDevice(_ subject: ModelPageSubject, location: ProjectLocation?, dark: Bool) async {
        let pixels = 1200
        if let file = subject.file, let location {
            guard file.kind == .model else { return }
            deviceRender = .rendering
            // 400 points at 3× is Library's 1200-pixel bucket.
            let image = await thumbnails.image(for: file, side: 400, scale: 3, in: location)
            deviceRender = image.map(DeviceRender.ready) ?? .failed
            return
        }
        guard let item = subject.item else { return }
        let mesh: TriangleMesh?
        if let original = BuiltOriginal(item) {
            if case .none = deviceRender { deviceRender = .rendering }
            do {
                let result = try await original.build(values)
                builtSize = result.size.map { Dimensions(x: Double($0.x), y: Double($0.y), z: Double($0.z)) }
                mesh = result.triangleMesh
            } catch {
                // Sizes the core can't build: the sizes say why, and the last picture stays.
                if case .rendering = deviceRender { deviceRender = .failed }
                return
            }
        } else if let local = downloads.values.first?.first {
            if case .none = deviceRender { deviceRender = .rendering }
            mesh = await Task.detached(priority: .userInitiated) {
                try? PreviewModelLoader.load(contentsOf: local, maxTriangles: 60_000,
                                             readLimit: PreviewModelLoader.previewReadLimit).mesh
            }.value
        } else {
            return
        }
        guard let mesh else { deviceRender = .failed; return }
        let tint: SIMD3<Double> = dark ? [0.72, 0.76, 0.82] : [0.55, 0.60, 0.68]
        let image = await Task.detached(priority: .userInitiated) {
            ModelSnapshot.render(mesh, pixels: pixels, color: tint).map { UIImage(cgImage: $0) }
        }.value
        deviceRender = image.map(DeviceRender.ready) ?? .failed
    }
}
