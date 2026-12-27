// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The plate's bars: the X leading; the Inspector toggle and the overflow (Arrange All, View in
/// AR, Help) trailing; at the bottom Undo and Redo, Prepare · Preview once there's G-code, and
/// the slice button.
struct PlateToolbar: ToolbarContent {
    @Bindable var model: WorkspaceModel
    /// False where another column carries the X (the iPad's object list, when shown).
    var showsClose = true
    /// A print is being started: the plate and its Print page stay in place until it has an answer.
    var isStartingPrint = false
    let close: () -> Void
    let toggleInspector: () -> Void
    /// Opens the inspector at a page.
    let open: (WorkspaceModel.InspectorPage) -> Void
    let help: () -> Void

    var body: some ToolbarContent {
        if showsClose {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close, action: close)
                    .keyboardShortcut("w", modifiers: .command)
                    .disabled(isStartingPrint)
                    .accessibilityIdentifier("plate.close")
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button(action: toggleInspector) {
                Label { Text("Inspector", tableName: "Plate", comment: "Plate: shows or hides the inspector") }
                    icon: { Image(systemName: "sidebar.trailing") }
            }
            .disabled(isStartingPrint)
            .accessibilityIdentifier("plate.inspector")
        }
        ToolbarItemGroup(placement: .secondaryAction) {
            Button { model.editor.arrange() } label: {
                Label { Text("Arrange All", tableName: "Plate", comment: "Plate: spreads the objects over the bed") }
                    icon: { Image(systemName: "square.grid.2x2") }
            }
            .disabled(model.editor.plate.objects.count < 2)
            Button { model.showAR() } label: {
                Label { Text("View in AR", tableName: "Plate", comment: "Plate: the model, or the whole plate, life size through the camera") }
                    icon: { Image(systemName: "arkit") }
            }
            .disabled(model.editor.plate.objects.isEmpty || model.isPreparingAR)
            Button(action: help) {
                Label { Text("Help", tableName: "Plate", comment: "Plate: opens the plate's help page") }
                    icon: { Image(systemName: "questionmark.circle") }
            }
        }
        ToolbarItemGroup(placement: .bottomBar) {
            Button { model.editor.undo() } label: {
                Label { Text("Undo", tableName: "Plate", comment: "Plate: undoes the last change") }
                    icon: { Image(systemName: "arrow.uturn.backward") }
            }
            .disabled(!model.editor.canUndo)
            .accessibilityLabel(Self.actionName(Text("Undo", tableName: "Plate", comment: "Plate: undoes the last change"),
                                                model.editor.history.undoName))
            .accessibilityIdentifier("plate.undo")
            Button { model.editor.redo() } label: {
                Label { Text("Redo", tableName: "Plate", comment: "Plate: redoes the change undone") }
                    icon: { Image(systemName: "arrow.uturn.forward") }
            }
            .disabled(!model.editor.canRedo)
            .accessibilityLabel(Self.actionName(Text("Redo", tableName: "Plate", comment: "Plate: redoes the change undone"),
                                                model.editor.history.redoName))
            .accessibilityIdentifier("plate.redo")
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        if model.hasGCode {
            ToolbarItem(placement: .bottomBar) {
                PlateModeSwitchView(mode: $model.mode)
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
        }
        ToolbarItem(placement: .bottomBar) {
            PlateSliceButtonView(model: model, isStartingPrint: isStartingPrint, open: open)
        }
    }

    /// "Undo Lay Flat": the button's word and the step it acts on, for VoiceOver.
    static func actionName(_ verb: Text, _ step: String?) -> Text {
        guard let step else { return verb }
        return Text("\(verb) \(step)", tableName: "Plate", comment: "Plate: Undo or Redo, then the step's name (Undo Lay Flat)")
    }
}
