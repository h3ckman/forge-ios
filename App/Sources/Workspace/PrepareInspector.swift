// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import simd
import ModelViewer

/// The Workspace's inspector in its own navigation stack. The first page holds what most
/// slices need; an object's numbers, the full profile lists and Print / Export are pages
/// pushed onto it, so nothing stacks a second sheet over the phone's inspector sheet.
struct WorkspaceInspector: View {
    @Bindable var model: WorkspaceModel
    /// In the compact layouts the object list lives here (there's no navigator column).
    var showsObjects: Bool
    /// The phone's sheet and side panel have no room for a title bar on the first page.
    var hidesRootBar = false
    var hide: (() -> Void)?

    var body: some View {
        NavigationStack(path: $model.inspectorPath) {
            PrepareInspector(model: model, showsObjects: showsObjects)
                .navigationTitle("Inspector")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(hidesRootBar ? .hidden : .automatic, for: .navigationBar)
                .toolbar {
                    if let hide {
                        Button("Hide Inspector", systemImage: "sidebar.trailing", action: hide)
                    }
                }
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
                ObjectInspector(editor: model.editor, object: object)
            } else {
                ContentUnavailableView("No object selected", systemImage: "cube.transparent")
            }
        case .machine:
            if let selection = Binding($model.selection) {
                ProfileList(title: "Machine", choices: model.profiles.printers, selection: selection.printer)
            }
        case .process:
            if let selection = Binding($model.selection) {
                ProfileList(title: "Process", choices: model.processChoices, selection: selection.process)
            }
        case .filament:
            if let selection = Binding($model.selection) {
                ProfileList(title: "Filament", choices: model.filamentChoices, selection: selection.filament)
            }
        case .handOff:
            SliceHandOffView(model: model)
        }
    }
}

/// The inspector's first page: Slice and its result (first, so they show in the phone's
/// smallest sheet detent), the profiles and the settings people change most, the objects,
/// and the slicer's details behind a disclosure.
struct PrepareInspector: View {
    @Bindable var model: WorkspaceModel
    var showsObjects: Bool
    @State private var showsDetails = false

    var body: some View {
        Form {
            SliceSection(model: model)
            ProfilesSection(model: model)
            if model.mode == .prepare {
                if showsObjects {
                    objectsSection
                } else if let object = model.editor.selectedObject {
                    Section("Selected object") {
                        NavigationLink(value: WorkspaceModel.InspectorPage.object(object.id)) {
                            ObjectRow(object: object, fits: model.editor.fit(of: object.id).fits)
                        }
                    }
                }
            }
            Section {
                DisclosureGroup("Slicer and machine", isExpanded: $showsDetails) {
                    SlicerDetailRows(model: model)
                }
            }
        }
    }

    private var objectsSection: some View {
        Section("Objects") {
            ForEach(model.editor.plate.objects) { object in
                NavigationLink(value: WorkspaceModel.InspectorPage.object(object.id)) {
                    ObjectRow(object: object, fits: model.editor.fit(of: object.id).fits)
                }
                .accessibilityAddTraits(model.editor.selection == object.id ? .isSelected : [])
            }
            Button("Add Model…", systemImage: "plus") { model.showingImporter = true }
            if model.editor.plate.objects.count > 1 {
                Button("Arrange", systemImage: "square.grid.2x2") { model.editor.arrange() }
            }
        }
    }
}

/// One profile list (the engine's machines, processes or filaments), grouped by vendor, with
/// the full names that a menu would cut short.
struct ProfileList: View {
    let title: LocalizedStringKey
    let choices: [ProfileChoice]
    @Binding var selection: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollViewReader { proxy in
            list.onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        .overlay {
            if groups.isEmpty { ContentUnavailableView.search(text: query) }
        }
    }

    private var list: some View {
        List {
            ForEach(groups, id: \.vendor) { group in
                Section {
                    ForEach(group.choices) { choice in
                        Button {
                            selection = choice.id
                            dismiss()
                        } label: {
                            HStack {
                                Text(choice.name)
                                Spacer(minLength: Tokens.Spacing.s)
                                if choice.id == selection {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                        .tint(.primary)
                        .accessibilityAddTraits(choice.id == selection ? .isSelected : [])
                        .id(choice.id)
                    }
                } header: {
                    if groups.count > 1 { Text(group.vendor) }
                }
            }
        }
    }

    private var groups: [(vendor: String, choices: [ProfileChoice])] {
        let matching = query.isEmpty ? choices : choices.filter { $0.name.localizedStandardContains(query) }
        var order: [String] = []
        var byVendor: [String: [ProfileChoice]] = [:]
        for choice in matching {
            let vendor = choice.vendor ?? ""
            if byVendor[vendor] == nil { order.append(vendor) }
            byVendor[vendor, default: []].append(choice)
        }
        return order.map { ($0, byVendor[$0] ?? []) }
    }
}

/// The selected object's numbers, on a page of its own. Typed values are exact (no
/// snapping); objects stay on the bed.
struct ObjectInspector: View {
    let editor: PlateEditor
    let object: PlateObject
    @State private var uniform = true

    var body: some View {
        Form {
            Section {
                LabeledContent("Name") {
                    TextField("Name", text: Binding(get: { object.name }, set: { editor.rename(object.id, to: $0) }))
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.done)
                }
                if !editor.fit(of: object.id).fits {
                    Label("Outside the build volume", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Tokens.Color.Status.critical)
                }
            }
            Section("Position") {
                let c = object.worldBounds.center
                NumberRow(label: "X", value: c.x, unit: "mm") { move(x: $0 - c.x) }
                NumberRow(label: "Y", value: c.y, unit: "mm") { move(y: $0 - c.y) }
            }
            Section("Rotation") {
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
            Section("Size") {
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
            }
            ObjectActions(editor: editor, id: object.id)
        }
        .navigationTitle(object.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func move(x: Double = 0, y: Double = 0) {
        var t = object.transform
        t.position += SIMD3(x, y, 0)
        editor.setTransform(object.id, t, name: "Move")
    }
}

/// A labeled number that commits on Return or when focus leaves.
struct NumberRow: View {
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

    /// Two decimals at most, and never "-0": rotations land a hair below zero.
    static func format(_ v: Double) -> String {
        var r = (v * 100).rounded() / 100
        if r == 0 { r = 0 }
        return r == r.rounded() ? String(format: "%.0f", r) : String(format: "%.2f", r)
    }
}
