// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ModelViewer

/// An open Workspace: one model per presentation, so each window gets its own (D-25).
struct WorkspaceSession: Identifiable {
    let id = UUID()
    let model: WorkspaceModel
}

/// Opens the Workspace from anywhere (Create, a model in Projects). Set by `RootView`.
struct OpenWorkspaceAction {
    var open: @MainActor (WorkspaceSession) -> Void = { _ in }

    /// An empty plate; `importing` opens the Files picker straight away.
    @MainActor func empty(title: String, importing: Bool = false, testCube: Bool = false) {
        let model = WorkspaceModel(title: title)
        if testCube { model.addTestCube() }
        model.showingImporter = importing
        open(WorkspaceSession(model: model))
    }

    /// A plate with objects already read from a file.
    @MainActor func with(_ objects: [ImportedObject], title: String) {
        let model = WorkspaceModel(title: title)
        model.editor.add(objects)
        open(WorkspaceSession(model: model))
    }
}

extension EnvironmentValues {
    @Entry var openWorkspace = OpenWorkspaceAction()
}
