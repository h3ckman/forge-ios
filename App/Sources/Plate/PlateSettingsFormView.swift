// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The inspector's first page: once sliced, the slice's summary and the G-code check; the print
/// settings (the three profiles and the settings people change most); the objects in the compact
/// layouts; the slicer and the build volume behind a disclosure.
struct PlateSettingsFormView: View {
    @Bindable var model: WorkspaceModel
    /// The compact layouts list the objects here; the iPad's navigator column has them otherwise.
    let showsObjects: Bool
    let importModel: () -> Void
    @State private var showsDetails = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Form {
            sliceSection
            checkSection
            printSettings
            if model.mode == .prepare {
                if showsObjects {
                    objectsSection
                } else if let object = model.editor.selectedObject {
                    Section {
                        NavigationLink(value: WorkspaceModel.InspectorPage.object(object.id)) {
                            PlateObjectListView.row(object, fits: model.editor.fit(of: object.id).fits)
                        }
                    } header: {
                        Text("Selected Object", tableName: "Plate", comment: "Plate: inspector section with the selected object")
                    }
                }
            }
            Section {
                DisclosureGroup(isExpanded: $showsDetails) {
                    slicerRows
                } label: {
                    Text("Slicer and Printer", tableName: "Plate", comment: "Plate: inspector, the slicer and the build volume")
                }
            }
        }
        .accessibilityIdentifier("plate.inspector.settings")
    }

    // MARK: Slice

    @ViewBuilder private var sliceSection: some View {
        if model.result != nil || failure != nil {
            Section {
                if let result = model.result {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        SliceSummary(.init(printTime: .seconds(result.duration), filamentGrams: result.filamentGrams,
                                           filamentMeters: result.filamentMeters, layers: result.layers, slicer: result.slicer,
                                           slicerVersion: result.slicerVersion, warnings: result.warnings))
                        if model.resultIsStale {
                            Label {
                                Text("The plate or its settings changed since this slice.", tableName: "Plate", comment: "Plate: the slice is out of date")
                            } icon: {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if let folder = model.savedFolder {
                        Label {
                            Text("Saved in \(folder.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent) › slices",
                                 tableName: "Plate", comment: "Plate: where the slice was saved; the project's name")
                        } icon: {
                            Image(systemName: "folder")
                        }
                        .font(.footnote).foregroundStyle(.secondary)
                    } else if let error = model.saveError {
                        Label {
                            Text("Couldn't save into the project: \(error)", tableName: "Plate", comment: "Plate: saving the slice failed")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle")
                        }
                        .font(.footnote).foregroundStyle(Tokens.Color.Status.warning)
                    }
                }
                if let failure {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        Label {
                            Text(failure.message)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle")
                        }
                        .foregroundStyle(Tokens.Color.Status.critical)
                        if let advice = failure.advice {
                            Text(advice).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Slice", tableName: "Plate", comment: "Plate: inspector section with the slice's result")
            }
        }
    }

    private var failure: (message: String, advice: String?)? {
        if case .failed(let message, let advice) = model.slice { (message, advice) } else { nil }
    }

    @ViewBuilder private var checkSection: some View {
        if model.hasGCode {
            if model.isChecking {
                Section {
                    ProgressView { Text("Checking the G-code…", tableName: "Plate", comment: "Plate: while the G-code check runs") }
                } header: {
                    Text("G-code Check", tableName: "Plate", comment: "Plate: inspector section with what the G-code check found")
                }
            } else if let check = model.check {
                Section {
                    if check.findings.isEmpty {
                        Label {
                            Text("No problems found", tableName: "Plate", comment: "Plate: the G-code check passed")
                        } icon: {
                            Image(systemName: "checkmark.seal")
                        }
                        .foregroundStyle(Tokens.Color.Status.success)
                    }
                    ForEach(check.findings.sorted { $0.severity > $1.severity }) { finding in
                        Self.findingRow(finding)
                    }
                } header: {
                    Text("G-code Check", tableName: "Plate", comment: "Plate: inspector section with what the G-code check found")
                } footer: {
                    if !check.isPassing {
                        Text("Printing is blocked until a new slice passes.", tableName: "Plate", comment: "Plate: under a failed G-code check")
                    }
                }
            }
        }
    }

    /// One finding of the G-code check: its symbol and severity's color, the message, the line.
    static func findingRow(_ finding: GCodeCheck.Finding) -> some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(finding.message)
                if let line = finding.line {
                    Text("Line \(line)", tableName: "Plate", comment: "Plate: the G-code line a finding is on")
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        } icon: {
            switch finding.severity {
            case .failure: Image(systemName: "xmark.octagon.fill").foregroundStyle(Tokens.Color.Status.critical)
            case .warning: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tokens.Color.Status.warning)
            case .notice: Image(systemName: "info.circle").foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Print settings

    private var printSettings: some View {
        Section {
            LabeledContent {
                if let printer = model.printer { Text(printer.name) } else {
                    Text("None (Export)", tableName: "Plate", comment: "Plate: no saved printer, so the slice is exported")
                }
            } label: {
                Text("Printer", tableName: "Plate", comment: "Plate: the saved printer the plate is for")
            }
            slicerChoice
            switch model.profilesState {
            case .loading:
                LabeledContent {
                    ProgressView()
                } label: {
                    Text("Profiles", tableName: "Plate", comment: "Plate: while the slicer's profiles load")
                }
            case .failed(let reason):
                Label { Text(reason) } icon: { Image(systemName: "exclamationmark.triangle") }
                    .foregroundStyle(Tokens.Color.Status.warning)
            case .loaded:
                // The slicer's line says it already.
                if let question = model.question, !model.isMissingItsSlicer {
                    Label { Text(question) } icon: {
                        Image(systemName: "questionmark.circle.fill").foregroundStyle(Tokens.Color.Status.warning)
                    }
                    .accessibilityIdentifier("plate.inspector.question")
                }
                profileRow(Text("Printer Profile", tableName: "Plate", comment: "Plate: the slicer's machine profile"), page: .machine,
                           name: model.printerProfile?.name)
                // Both depend on the printer.
                if model.printerProfile != nil {
                    profileRow(Text("Process", tableName: "Plate", comment: "Plate: the slicer's process profile"), page: .process,
                               name: model.processChoices.first { $0.id == model.picks.process }?.shortName)
                    profileRow(Text("Filament", tableName: "Plate", comment: "Plate: the slicer's filament profile"), page: .filament,
                               name: model.filamentChoices.first { $0.id == model.picks.filament }?.shortName)
                }
                if model.selection != nil { commonSettings }
            }
        } header: {
            Text("Print Settings", tableName: "Plate", comment: "Plate: inspector section with the profiles and settings")
        } footer: {
            if model.printer == nil, model.profilesState == .loaded {
                Text("Add a printer in Settings to have its printer profile chosen for you and to print from here.", tableName: "Plate",
                     comment: "Plate: under Print Settings with no saved printer")
            }
        }
        .disabled(model.isSlicing)
    }

    /// The slicers that know the printer, when there's more than one, the ones that couldn't be
    /// read, and what switching changed.
    @ViewBuilder private var slicerChoice: some View {
        if model.profilesState == .loaded, model.slicerChoices.count > 1 {
            // A menu's one line cuts the name at the largest text sizes; a link's value wraps.
            if textSize.isAccessibilitySize {
                slicerPicker.pickerStyle(.navigationLink)
            } else {
                slicerPicker
            }
        }
        if model.profilesState == .loaded {
            ForEach(model.unreadableSlicers) { slicer in
                Label { Text(slicer.message) } icon: {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
                }
                .accessibilityIdentifier("plate.inspector.slicer-unreadable")
            }
        }
        if let change = model.slicerChange, !change.isEmpty { PlateSlicerChangeView(change: change) }
    }

    private var slicerPicker: some View {
        Picker(selection: Binding { model.slicer.id } set: { model.chooseSlicer($0) }) {
            ForEach(model.slicerChoices, id: \.id) { slicer in
                Text(verbatim: slicer.title).tag(slicer.id)
            }
        } label: {
            Text("Slicer", tableName: "Plate", comment: "Plate: the slicing engine and its version")
        }
        .accessibilityIdentifier("plate.inspector.slicer")
    }

    /// `name` is nil while there's none chosen.
    private func profileRow(_ title: Text, page: WorkspaceModel.InspectorPage, name: String?) -> some View {
        NavigationLink(value: page) {
            LabeledContent {
                if let name { Text(name).lineLimit(2) } else {
                    Text("Choose…", tableName: "Plate", comment: "Plate: a print setting that has to be chosen first")
                }
            } label: {
                title
            }
        }
    }

    /// The settings people change most, on top of the process; the first choice keeps the
    /// process's own value, and shows it.
    @ViewBuilder private var commonSettings: some View {
        let process = model.processValues
        Picker(selection: $model.settings.layerHeight) {
            Text(Self.fromProcess(process?.layerHeight.map(Self.millimeters))).tag(Double?.none)
            ForEach(Self.layerHeights(nozzle: model.printerProfile?.nozzleDiameter), id: \.self) { h in
                Text(Self.millimeters(h)).tag(Optional(h))
            }
        } label: {
            Text("Layer Height", tableName: "Plate", comment: "Plate: the process's layer height")
        }
        Picker(selection: $model.settings.infillDensity) {
            Text(Self.fromProcess(process?.infillDensity.map(Self.percent))).tag(Double?.none)
            ForEach(Self.infillDensities, id: \.self) { d in
                Text(Self.percent(d)).tag(Optional(d))
            }
        } label: {
            Text("Infill", tableName: "Plate", comment: "Plate: the process's infill density")
        }
        Picker(selection: $model.settings.supports) {
            Text(Self.fromProcess(process?.supports.map(Self.name))).tag(CommonSettings.Supports?.none)
            ForEach(CommonSettings.Supports.allCases, id: \.self) { s in
                Text(Self.name(s)).tag(Optional(s))
            }
        } label: {
            Text("Supports", tableName: "Plate", comment: "Plate: the process's supports")
        }
        if !model.settings.isEmpty {
            Button { model.settings = CommonSettings() } label: {
                Label { Text("Use the Process's Settings", tableName: "Plate", comment: "Plate: clears the changed settings") }
                    icon: { Image(systemName: "arrow.uturn.backward") }
            }
        }
    }

    // MARK: Objects

    private var objectsSection: some View {
        Section {
            ForEach(model.editor.plate.objects) { object in
                NavigationLink(value: WorkspaceModel.InspectorPage.object(object.id)) {
                    PlateObjectListView.row(object, fits: model.editor.fit(of: object.id).fits)
                }
                .accessibilityAddTraits(model.editor.selection == object.id ? .isSelected : [])
            }
            Button(action: importModel) {
                Label { Text("Import a Model…", tableName: "Plate", comment: "Plate: opens Files for a model") }
                    icon: { Image(systemName: "square.and.arrow.down") }
            }
            if model.editor.plate.objects.count > 1 {
                Button { model.editor.arrange() } label: {
                    Label { Text("Arrange All", tableName: "Plate", comment: "Plate: spreads the objects over the bed") }
                        icon: { Image(systemName: "square.grid.2x2") }
                }
            }
        } header: {
            Text("Objects", tableName: "Plate", comment: "Plate: inspector section listing the objects")
        }
    }

    // MARK: Slicer and printer

    @ViewBuilder private var slicerRows: some View {
        LabeledContent {
            Text(verbatim: "\(model.slicer.title) \(model.slicer.version)")
        } label: {
            Text("Slicer", tableName: "Plate", comment: "Plate: the slicing engine and its version")
        }
        LabeledContent {
            let v = model.editor.plate.machine.volume.max
            Text("\(Int(v.x)) × \(Int(v.y)) × \(Int(v.z)) mm", tableName: "Plate", comment: "Plate: the build volume, width × depth × height")
                .monospacedDigit()
        } label: {
            Text("Build Volume", tableName: "Plate", comment: "Plate: the printer's build volume")
        }
    }

    // MARK: Values

    /// The choice that keeps the process's value: "0.20 mm (process)", or "Process" until the
    /// engine says what the value is.
    static func fromProcess(_ value: String?) -> String {
        guard let value else { return String(localized: "Process", table: "Plate", comment: "Plate: a setting left to the process") }
        return String(localized: "\(value) (process)", table: "Plate", comment: "Plate: a setting's value taken from the process profile")
    }

    static func millimeters(_ h: Double) -> String { h.formatted(.number.precision(.fractionLength(2))) + " mm" }
    static func percent(_ d: Double) -> String { (d / 100).formatted(.percent) }

    static func name(_ supports: CommonSettings.Supports) -> String {
        switch supports {
        case .off: String(localized: "Off", table: "Plate", comment: "Plate: supports")
        case .normal: String(localized: "Normal", table: "Plate", comment: "Plate: supports")
        case .tree: String(localized: "Tree", table: "Plate", comment: "Plate: supports")
        }
    }

    static let infillDensities: [Double] = [0, 5, 10, 15, 20, 25, 30, 40, 50, 75, 100]

    /// Layer heights from a fifth to four fifths of the nozzle, in 0.04 mm steps.
    static func layerHeights(nozzle: Double?) -> [Double] {
        let d = nozzle ?? 0.4
        return stride(from: 0.04, through: 1.2, by: 0.04)
            .map { ($0 * 100).rounded() / 100 }
            .filter { $0 >= d * 0.2 - 1e-9 && $0 <= d * 0.8 + 1e-9 }
    }
}
