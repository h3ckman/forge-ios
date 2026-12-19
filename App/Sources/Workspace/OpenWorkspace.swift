// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ModelViewer

/// An open Workspace: one model per presentation, so each window gets its own (D-25).
struct WorkspaceSession: Identifiable {
    let id = UUID()
    let model: WorkspaceModel
    /// The view the plate zooms out of, in the root's `plateZoom` namespace; nil opens it with
    /// the cover's own transition.
    var zoomSource: AnyHashable? = nil
}

/// Opens the Workspace from anywhere (Create, a model in Library, *New Plate*, a kept plate).
/// Set by `RootView`.
struct OpenWorkspaceAction {
    var open: @MainActor (WorkspaceSession) -> Void = { _ in }

    /// An empty plate; `importing` opens the Files picker straight away.
    @MainActor func empty(title: String, importing: Bool = false, testCube: Bool = false, zoomSource: AnyHashable? = nil) {
        let model = WorkspaceModel(title: title, printer: PrinterLibrary.shared.selected)
        if testCube { model.addTestCube() }
        model.showingImporter = importing
        model.markClean()
        open(WorkspaceSession(model: model, zoomSource: zoomSource))
    }

    /// A plate with objects already read from a file; slices are saved into `destination`
    /// (the model's iteration folder) when there is one.
    @MainActor func with(_ objects: [ImportedObject], title: String, destination: SliceDestination? = nil,
                         zoomSource: AnyHashable? = nil) {
        let model = WorkspaceModel(title: title, printer: PrinterLibrary.shared.selected, destination: destination)
        model.editor.add(objects)
        model.markClean()
        open(WorkspaceSession(model: model, zoomSource: zoomSource))
    }

    /// A kept plate (*Continue* in Library), reopened as it was kept.
    @MainActor func kept(_ plate: KeptPlate, from store: KeptPlates = .shared, zoomSource: AnyHashable? = nil) async throws {
        open(WorkspaceSession(model: try await store.restore(plate), zoomSource: zoomSource))
    }
}

extension EnvironmentValues {
    @Entry var openWorkspace = OpenWorkspaceAction()
}
