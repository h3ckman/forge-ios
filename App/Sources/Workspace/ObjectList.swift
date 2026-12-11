// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ModelViewer

/// The navigator in Prepare: the objects on the plate. Selection here drives the canvas and
/// the inspector (forge docs/ui-design.md, "ObjectList").
struct ObjectList: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        @Bindable var editor = model.editor
        List(selection: $editor.selection) {
            Section {
                ForEach(model.editor.plate.objects) { object in
                    ObjectRow(object: object, fits: model.editor.fit(of: object.id).fits)
                        .tag(object.id)
                        .contextMenu { ObjectActions(editor: model.editor, id: object.id) }
                }
                .onDelete { offsets in
                    for i in offsets { model.editor.remove(model.editor.plate.objects[i].id) }
                }
            } header: {
                Text("Plate 1 · \(model.editor.plate.machine.name)")
            } footer: {
                if model.editor.plate.objects.isEmpty { Text("No models yet.") }
            }
            Section {
                Button("Add Model…", systemImage: "plus") { model.showingImporter = true }
                Button("Arrange", systemImage: "square.grid.2x2") { model.editor.arrange() }
                    .disabled(model.editor.plate.objects.count < 2)
            }
        }
    }
}

struct ObjectRow: View {
    let object: PlateObject
    let fits: Bool

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(object.name).lineLimit(1)
                Text(sizeText).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        } icon: {
            Image(systemName: fits ? "cube" : "exclamationmark.triangle.fill")
                .foregroundStyle(fits ? Color.secondary : Color(Tokens.Color.Status.critical))
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(fits ? Text("") : Text("Outside the build volume"))
    }

    private var sizeText: String {
        let s = object.size
        let f = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        return "\(s.x.formatted(f)) × \(s.y.formatted(f)) × \(s.z.formatted(f)) mm"
    }
}

/// The same actions in context menus and the inspector. Sections rather than a divider:
/// a menu draws them as groups, and a form as its own groups instead of an empty row.
struct ObjectActions: View {
    let editor: PlateEditor
    let id: UUID

    var body: some View {
        Section {
            Button("Lay Flat", systemImage: "arrow.down.to.line") { editor.autoLayFlat(id) }
            Button("Lay on Face…", systemImage: "square.on.square.squareshape.controlhandles") {
                editor.selection = id
                editor.isPickingFace = true
            }
            Button("Center on Bed", systemImage: "scope") { editor.center(id) }
            Button("Duplicate", systemImage: "plus.square.on.square") { editor.duplicate(id) }
        }
        Section {
            Button("Delete", systemImage: "trash", role: .destructive) { editor.remove(id) }
        }
    }
}
