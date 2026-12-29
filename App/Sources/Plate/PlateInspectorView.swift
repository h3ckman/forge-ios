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
            PlateProfilePickerView(title: Text("Printer Profile", tableName: "Plate", comment: "Plate: the slicer's machine profiles"),
                                   choices: model.profiles.printers, suggestions: model.printerSuggestions, note: printerNote,
                                   selection: $model.picks.printer)
        case .process:
            PlateProfilePickerView(title: Text("Process", tableName: "Plate", comment: "Plate: the slicer's process profiles"),
                                   choices: model.processChoices, selection: $model.picks.process)
        case .filament:
            PlateProfilePickerView(title: Text("Filament", tableName: "Plate", comment: "Plate: the slicer's filament profiles"),
                                   choices: model.filamentChoices, selection: $model.picks.filament)
        case .handOff:
            PlateHandOffView(handOff: handOff)
        case .beforePrinting(let route, let gcode):
            PlateBeforePrintingView(handOff: handOff, route: route, gcode: gcode)
        }
    }

    /// Over the list of printers while the plate asks which one the saved printer is.
    private var printerNote: Text? {
        guard model.openQuestion == .machine else { return nil }
        guard model.isForSavedPrinter, let name = model.printer?.name else {
            return model.isMissingItsSlicer ? model.question.map(Text.init(verbatim:)) : nil
        }
        if model.isMissingItsSlicer, let question = model.question {
            return Text("\(question) For this plate, you can choose a printer with the same bed, height and nozzle as \(name).",
                        tableName: "Plate", comment: "Plate: over the list of printers when the slicer that knows the printer may be one that can't be read; that sentence, then the name the person gave the saved printer")
        }
        return Text("Thingforge can't tell which of these \(name) is. Choose it, or one with the same bed, height and nozzle. Your choice is kept with \(name).",
                    tableName: "Plate", comment: "Plate: over the list of printers; the name the person gave the saved printer, twice")
    }
}
