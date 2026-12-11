// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import simd
import ModelViewer

/// The Workspace's inspector: slice and its result (always first, so they show in the
/// sheet's smallest detent), the printer and profiles, then in Prepare the objects and the
/// selected object's numbers.
struct PrepareInspector: View {
    @Bindable var model: WorkspaceModel
    /// In the compact layouts the object list lives here (there's no navigator column).
    var showsObjects: Bool

    var body: some View {
        Form {
            SliceSection(model: model)
            ProfilesSection(model: model)
            if showsObjects && model.mode == .prepare {
                Section("Objects") {
                    ForEach(model.editor.plate.objects) { object in
                        Button {
                            model.editor.selection = object.id
                        } label: {
                            HStack {
                                ObjectRow(object: object, fits: model.editor.fit(of: object.id).fits)
                                Spacer()
                                if model.editor.selection == object.id {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                        .tint(.primary)
                        .accessibilityAddTraits(model.editor.selection == object.id ? .isSelected : [])
                    }
                    Button("Add Model…", systemImage: "plus") { model.showingImporter = true }
                    if model.editor.plate.objects.count > 1 {
                        Button("Arrange", systemImage: "square.grid.2x2") { model.editor.arrange() }
                    }
                }
            }
            if model.mode == .prepare, let object = model.editor.selectedObject {
                ObjectInspector(editor: model.editor, object: object)
            }
        }
    }
}

/// The selected object's numbers. Typed values are exact (no snapping); objects stay on the bed.
private struct ObjectInspector: View {
    let editor: PlateEditor
    let object: PlateObject
    @State private var uniform = true

    var body: some View {
        Section {
            TextField("Name", text: Binding(get: { object.name }, set: { editor.rename(object.id, to: $0) }))
            if !editor.fit(of: object.id).fits {
                Label("Outside the build volume", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Tokens.Color.Status.critical)
            }
        } header: {
            Text("Object")
        }
        Section("Position (mm)") {
            let c = object.worldBounds.center
            NumberRow(label: "X", value: c.x, unit: "mm") { move(x: $0 - c.x) }
            NumberRow(label: "Y", value: c.y, unit: "mm") { move(y: $0 - c.y) }
        }
        Section("Rotation (°)") {
            let e = object.transform.eulerDegrees
            ForEach(Axis.allCases, id: \.self) { axis in
                NumberRow(label: LocalizedStringKey(axis.name), value: e[axis.rawValue], unit: "°") { v in
                    var t = object.transform
                    var angles = e
                    angles[axis.rawValue] = v
                    t.eulerDegrees = angles
                    editor.setTransform(object.id, t, name: "Rotate")
                }
            }
        }
        Section {
            let size = object.mesh.bounds.size * object.transform.scale
            ForEach(Axis.allCases, id: \.self) { axis in
                NumberRow(label: LocalizedStringKey(axis.name), value: size[axis.rawValue], unit: "mm") { v in
                    var s = size
                    s[axis.rawValue] = max(0.01, v)
                    editor.setSize(object.id, s, uniform: uniform)
                }
            }
            NumberRow(label: "Scale", value: object.transform.scale.x * 100, unit: "%") { v in
                var t = object.transform
                let f = max(0.001, v / 100)
                t.scale = uniform ? SIMD3(repeating: f) : SIMD3(f, t.scale.y, t.scale.z)
                editor.setTransform(object.id, t, name: "Scale")
            }
            Toggle("Keep proportions", isOn: $uniform)
        } header: {
            Text("Size")
        }
        Section {
            ObjectActions(editor: editor, id: object.id)
        }
    }

    private func move(x: Double = 0, y: Double = 0) {
        var t = object.transform
        t.position += SIMD3(x, y, 0)
        editor.setTransform(object.id, t, name: "Move")
    }
}

/// A labeled number that commits on Return or when focus leaves.
private struct NumberRow: View {
    let label: LocalizedStringKey
    let value: Double
    let unit: String
    let commit: (Double) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        LabeledContent {
            HStack(spacing: 4) {
                TextField(label, text: $text)
                    .keyboardType(.numbersAndPunctuation)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($focused)
                    .onSubmit(apply)
                Text(unit).foregroundStyle(.secondary)
            }
        } label: {
            Text(label)
        }
        .onAppear { text = Self.format(value) }
        .onChange(of: value) { _, v in if !focused { text = Self.format(v) } }
        .onChange(of: focused) { _, f in if !f { apply() } }
    }

    private func apply() {
        let normalized = text.replacingOccurrences(of: ",", with: ".")
        guard let v = Double(normalized), v.isFinite else { text = Self.format(value); return }
        guard abs(v - value) > 1e-6 else { text = Self.format(value); return }
        commit(v)
        text = Self.format(v)
    }

    static func format(_ v: Double) -> String {
        let r = (v * 100).rounded() / 100
        return r == r.rounded() ? String(format: "%.0f", r) : String(format: "%.2f", r)
    }
}
