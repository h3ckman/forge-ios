// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import simd
import ModelViewer

/// The inspector in Prepare: slice (always first, so it shows in the sheet's smallest
/// detent), the printer and profiles, the selected object's numbers, and plate actions.
struct PrepareInspector: View {
    @Bindable var model: WorkspaceModel
    /// In the compact layouts the object list lives here (there's no navigator column).
    var showsObjects: Bool

    var body: some View {
        Form {
            SliceSection(model: model)
            Section("Printer") {
                LabeledContent("Printer") {
                    Text(model.editor.plate.machine.name)
                }
                LabeledContent("Build volume") {
                    let v = model.editor.plate.machine.volume.max
                    Text("\(Int(v.x)) × \(Int(v.y)) × \(Int(v.z)) mm").monospacedDigit()
                }
                LabeledContent("Slicer") {
                    Text(model.slicer.name)
                }
                Picker("Process", selection: $model.process) {
                    ForEach(model.slicer.processes, id: \.self) { Text($0) }
                }
                Picker("Filament", selection: $model.filament) {
                    ForEach(model.slicer.filaments, id: \.self) { Text($0) }
                }
            }
            if showsObjects {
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
            if let object = model.editor.selectedObject {
                ObjectInspector(editor: model.editor, object: object)
            }
        }
    }
}

private struct SliceSection: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        Section {
            switch model.slice {
            case .slicing(let progress, let stage):
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: progress) { Text(stage) }
                    Button("Cancel", role: .cancel) { model.cancelSlice() }
                }
            default:
                Button {
                    model.startSlice()
                } label: {
                    Label("Slice", systemImage: "square.stack.3d.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canSlice)
                if let blocker = model.sliceBlocker {
                    Text(blocker).font(.footnote).foregroundStyle(.secondary)
                }
            }
            if case .done(let summary) = model.slice {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summaryLine(summary)).monospacedDigit()
                    if model.resultIsStale {
                        Label("The plate changed since this slice.", systemImage: "arrow.triangle.2.circlepath")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(summary.warnings, id: \.self) { warning in
                        Label(warning, systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if case .failed(let message) = model.slice {
                Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
            }
        }
    }

    private func summaryLine(_ s: SliceSummary) -> String {
        let time = Duration.seconds(s.duration).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
        let grams = s.filamentGrams.formatted(.number.precision(.fractionLength(s.filamentGrams < 10 ? 1 : 0)))
        return "\(time) · \(grams) g · \(s.layers) layers · \(s.slicer)"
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
                    .foregroundStyle(.red)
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
