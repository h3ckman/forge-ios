// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import UniformTypeIdentifiers
import ModelViewer

/// One Workspace: the plate editor, the mode, the slicer and its result. One per window
/// (forge docs/ui-design.md, "State"): the layouts for every size class read this same
/// object, so resizing a window never loses the selection, the camera, or a slice.
@MainActor
@Observable
final class WorkspaceModel {
    enum Mode: String, CaseIterable, Identifiable {
        case prepare, preview
        var id: Self { self }
    }

    enum SliceState: Equatable {
        case idle
        case slicing(progress: Double, stage: String)
        case done(SliceSummary)
        case failed(String)
    }

    let title: String
    let editor: PlateEditor
    var mode: Mode = .prepare
    let slicer: any PlateSlicing
    var process: String
    var filament: String
    private(set) var slice: SliceState = .idle
    /// The plate revision the current result was sliced from.
    private(set) var slicedRevision: Int?
    var importError: String?
    private(set) var isImporting = false
    /// The Files picker is open.
    var showingImporter = false
    private var sliceTask: Task<Void, Never>?

    static let importTypes: [UTType] = MeshImport.supportedExtensions.compactMap { UTType(filenameExtension: $0) }

    init(title: String, plate: Plate = Plate(), slicer: any PlateSlicing = StandInSlicer()) {
        self.title = title
        editor = PlateEditor(plate: plate)
        self.slicer = slicer
        process = slicer.processes.dropFirst().first ?? slicer.processes.first ?? ""
        filament = slicer.filaments.first ?? ""
    }

    // MARK: Models

    /// Reads model files off the main actor and adds them to the plate.
    func importFiles(_ urls: [URL]) async {
        isImporting = true
        defer { isImporting = false }
        var all: [ImportedObject] = []
        var failures: [String] = []
        for url in urls {
            do {
                all += try await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try MeshImport.read(contentsOf: url)
                }.value
            } catch {
                failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if !all.isEmpty { editor.add(all) }
        importError = failures.isEmpty ? nil : failures.joined(separator: "\n")
    }

    /// A 20 mm calibration cube, so the Workspace works with no files at all (D-36).
    func addTestCube() {
        editor.add([ImportedObject(name: String(localized: "Test cube"), mesh: .box(size: [20, 20, 20]), placement: nil)])
    }

    // MARK: Slicing

    var isSlicing: Bool { if case .slicing = slice { true } else { false } }

    /// Why Slice is unavailable, or nil when it can run.
    var sliceBlocker: String? {
        if editor.plate.objects.isEmpty { return String(localized: "Add a model to slice.") }
        if !editor.plate.allFit { return String(localized: "Move or scale the models so everything fits the build volume.") }
        return nil
    }

    var canSlice: Bool { sliceBlocker == nil && !isSlicing }

    /// The result no longer matches the plate (something moved since).
    var resultIsStale: Bool {
        if case .done = slice { return slicedRevision != editor.plateRevision }
        return false
    }

    func startSlice() {
        guard canSlice else { return }
        let request = SliceRequest(plate: editor.plate, process: process, filament: filament)
        let revision = editor.plateRevision
        slice = .slicing(progress: 0, stage: String(localized: "Starting"))
        sliceTask = Task {
            do {
                for try await event in slicer.slice(request) {
                    switch event {
                    case .progress(let p, let stage): slice = .slicing(progress: p, stage: stage)
                    case .finished(let summary):
                        slice = .done(summary)
                        slicedRevision = revision
                    }
                }
            } catch is CancellationError {
                slice = .idle
            } catch {
                slice = .failed(error.localizedDescription)
            }
        }
    }

    func cancelSlice() {
        sliceTask?.cancel()
        sliceTask = nil
        slice = .idle
    }

    /// Waits for the slice in progress (tests).
    func waitForSlice() async { await sliceTask?.value }
}
