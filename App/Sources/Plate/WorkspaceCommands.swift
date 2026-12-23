// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI
import ForgeUI
import ModelViewer

extension FocusedValues {
    /// The plate in the focused window, which publishes itself with `focusedSceneValue`.
    @Entry var workspace: WorkspaceModel?
}

/// The plate's menu-bar commands (iPad) and keyboard shortcuts.
struct WorkspaceCommands: Commands {
    @FocusedValue(\.workspace) private var workspace

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { workspace?.editor.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(workspace?.editor.canUndo != true)
            Button("Redo") { workspace?.editor.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(workspace?.editor.canRedo != true)
        }
        CommandMenu("Plate") {
            Button("Add Model…") { workspace?.showingImporter = true }
                .keyboardShortcut("o", modifiers: .command)
            Button("Add a Test Cube") { workspace?.addTestCube() }
            Divider()
            Button("Slice") { workspace?.startSlice() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(workspace?.canSlice != true)
            Divider()
            Button("Arrange") { workspace?.editor.arrange() }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(workspace?.editor.plate.objects.isEmpty != false)
            Button("Lay Flat") { if let w = workspace, let id = w.editor.selection { w.editor.autoLayFlat(id) } }
                .disabled(workspace?.editor.selection == nil)
            Button("Center on Bed") { if let w = workspace, let id = w.editor.selection { w.editor.center(id) } }
                .disabled(workspace?.editor.selection == nil)
            Button("Duplicate") { if let w = workspace, let id = w.editor.selection { w.editor.duplicate(id) } }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(workspace?.editor.selection == nil)
        }
        CommandGroup(after: .toolbar) {
            Button("Reset View") { workspace?.editor.goHome() }
                .keyboardShortcut("0", modifiers: .command)
            Button("Zoom In") { workspace?.editor.zoom(steps: 1) }
                .keyboardShortcut("+", modifiers: .command)
            Button("Zoom Out") { workspace?.editor.zoom(steps: -1) }
                .keyboardShortcut("-", modifiers: .command)
        }
    }
}
