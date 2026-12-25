// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The plate's inspector in its own stack, on the model's path so every arrangement shows the
/// same page: the settings first, then an object's numbers, a profile list or the hand-off
/// pushed onto it, so nothing stacks a second sheet over the phone's inspector sheet (UI-15).
struct PlateInspectorView: View {
    @Bindable var model: WorkspaceModel
    let handOff: PlateHandOff
    /// The compact layouts list the objects in the inspector.
    let showsObjects: Bool
    /// The phone's sheet and side panel have no room for a bar on the first page.
    var hidesRootBar = false
    let importModel: () -> Void

    var body: some View {
        NavigationStack(path: $model.inspectorPath) {
            PlateSettingsFormView(model: model, showsObjects: showsObjects, importModel: importModel)
                .navigationTitle(Text("Plate", tableName: "Plate", comment: "Plate: the inspector's title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(hidesRootBar ? .hidden : .automatic, for: .navigationBar)
                .navigationDestination(for: WorkspaceModel.InspectorPage.self) { page in
                    destination(page)
                }
        }
        .onChange(of: model.editor.selection) { _, selection in model.followSelection(selection) }
    }

    @ViewBuilder private func destination(_ page: WorkspaceModel.InspectorPage) -> some View {
        switch page {
        case .object(let id):
            if let object = model.editor.plate.objects.first(where: { $0.id == id }) {
                PlateObjectFormView(editor: model.editor, object: object)
            } else {
                ContentUnavailableView {
                    Label {
                        Text("Nothing Selected", tableName: "Plate", comment: "Plate: an object's page after the object went")
                    } icon: {
                        Image(systemName: "cube.transparent")
                    }
                }
            }
        case .machine:
            if let selection = Binding($model.selection) {
                PlateProfilePickerView(title: Text("Printer Profile", tableName: "Plate", comment: "Plate: the slicer's machine profiles"),
                                       choices: model.profiles.printers, selection: selection.printer)
            }
        case .process:
            if let selection = Binding($model.selection) {
                PlateProfilePickerView(title: Text("Process", tableName: "Plate", comment: "Plate: the slicer's process profiles"),
                                       choices: model.processChoices, selection: selection.process)
            }
        case .filament:
            if let selection = Binding($model.selection) {
                PlateProfilePickerView(title: Text("Filament", tableName: "Plate", comment: "Plate: the slicer's filament profiles"),
                                       choices: model.filamentChoices, selection: selection.filament)
            }
        case .handOff:
            PlateHandOffView(handOff: handOff)
        case .beforePrinting(let route, let gcode):
            PlateBeforePrintingView(handOff: handOff, route: route, gcode: gcode)
        }
    }
}
