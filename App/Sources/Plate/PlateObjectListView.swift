// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import SwiftUI

/// The objects on the plate: the iPad's navigator column, and the inspector's Objects section in
/// the compact layouts. Selecting here selects on the canvas; each row's menu has the object's actions.
struct PlateObjectListView: View {
    @Bindable var model: WorkspaceModel
    let importModel: () -> Void

    var body: some View {
        @Bindable var editor = model.editor
        List(selection: $editor.selection) {
            Section {
                ForEach(model.editor.plate.objects) { object in
                    Self.row(object, fits: model.editor.fit(of: object.id).fits)
                        .tag(object.id)
                        .contextMenu { Self.actions(editor: model.editor, id: object.id) }
                }
                .onDelete { offsets in
                    let ids = offsets.map { model.editor.plate.objects[$0].id }
                    for id in ids { model.editor.remove(id) }
                }
            } header: {
                Text(model.editor.plate.machine.name)
            } footer: {
                if model.editor.plate.objects.isEmpty {
                    Text("No models yet.", tableName: "Plate", comment: "Plate: the object list with nothing on the plate")
                }
            }
            Section {
                Button(action: importModel) {
                    Label { Text("Import a Model…", tableName: "Plate", comment: "Plate: opens Files for a model") }
                        icon: { Image(systemName: "square.and.arrow.down") }
                }
                Button { model.editor.arrange() } label: {
                    Label { Text("Arrange All", tableName: "Plate", comment: "Plate: spreads the objects over the bed") }
                        icon: { Image(systemName: "square.grid.2x2") }
                }
                .disabled(model.editor.plate.objects.count < 2)
            }
        }
        .accessibilityIdentifier("plate.objects")
    }

    /// An object's name and size, with a caution symbol and words when it's outside the build volume.
    static func row(_ object: PlateObject, fits: Bool) -> some View {
        let s = object.size
        let f = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        return Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(object.name).lineLimit(1)
                Text("\(s.x.formatted(f)) × \(s.y.formatted(f)) × \(s.z.formatted(f)) mm", tableName: "Plate",
                     comment: "Plate: an object's size, width × depth × height")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                if !fits {
                    Text("Outside the build volume", tableName: "Plate", comment: "Plate: an object that doesn't fit")
                        .font(.caption).foregroundStyle(Tokens.Color.Status.warning)
                }
            }
        } icon: {
            Image(systemName: fits ? "cube" : "exclamationmark.triangle.fill")
                .foregroundStyle(fits ? AnyShapeStyle(.secondary) : AnyShapeStyle(Tokens.Color.Status.warning))
        }
        .accessibilityElement(children: .combine)
    }

    /// The object's actions, in its menus and at the end of its page: sections, so a menu draws
    /// them as groups and a form as its own.
    @ViewBuilder static func actions(editor: PlateEditor, id: UUID) -> some View {
        Section {
            Button { editor.autoLayFlat(id) } label: {
                Label { Text("Lay Flat", tableName: "Plate", comment: "Plate: lays the object on its flattest face") }
                    icon: { Image(systemName: "arrow.down.to.line") }
            }
            Button {
                editor.selection = id
                editor.isPickingFace = true
            } label: {
                Label { Text("Lay on Face…", tableName: "Plate", comment: "Plate: tap a face to put it on the bed") }
                    icon: { Image(systemName: "square.on.square.squareshape.controlhandles") }
            }
            Button { editor.center(id) } label: {
                Label { Text("Center on Plate", tableName: "Plate", comment: "Plate: moves the object to the bed's middle") }
                    icon: { Image(systemName: "align.horizontal.center") }
            }
            Button { editor.duplicate(id) } label: {
                Label { Text("Duplicate", tableName: "Plate", comment: "Plate: adds a copy of the object") }
                    icon: { Image(systemName: "plus.square.on.square") }
            }
        }
        Section {
            Button(role: .destructive) { editor.remove(id) } label: {
                Label { Text("Delete", tableName: "Plate", comment: "Plate: removes the object from the plate") }
                    icon: { Image(systemName: "trash") }
            }
        }
    }
}
