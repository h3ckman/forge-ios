// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import TipKit

/// Slice, its progress, and its result: the summary, the G-code check, and the way on to
/// Preview and Print. First in the inspector, so the phone's smallest sheet detent shows it;
/// once a slice is current, Preview and Print lead and Slice Again steps back.
struct SliceSection: View {
    @Bindable var model: WorkspaceModel
    @Environment(\.openHelp) private var openHelp
    private let firstSliceTip = FirstSliceTip()
    /// With the rebuilt screens, the first-slice tip points at Print instead of sitting under it.
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false

    /// A current slice with G-code: the next step is Preview or Print, not slicing again.
    private var nextStepsLead: Bool { model.hasGCode && !model.resultIsStale }

    var body: some View {
        // The next step on its own, on the sheet's background rather than in a card.
        Section {
            switch model.slice {
            case .slicing(let progress, let stage):
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ProgressView(value: progress) {
                        Text(stage)
                    } currentValueLabel: {
                        Text(progress.formatted(.percent.precision(.fractionLength(0))))
                    }
                    Button("Cancel", role: .cancel) { model.cancelSlice() }
                }
            default:
                Group {
                    if nextStepsLead { nextSteps } else { sliceButton(blockerBelow: false) }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
        } footer: {
            if !nextStepsLead, !model.isSlicing, let blocker = model.sliceBlocker {
                Text(blocker)
            }
        }
        if model.result != nil || model.slice.failure != nil {
            Section {
                if let result = model.result {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        SliceSummary(.init(printTime: .seconds(result.duration), filamentGrams: result.filamentGrams,
                                           filamentMeters: result.filamentMeters, layers: result.layers, slicer: result.slicer,
                                           slicerVersion: result.slicerVersion, warnings: result.warnings))
                        if model.resultIsStale {
                            Label("The plate or its settings changed since this slice.", systemImage: "arrow.triangle.2.circlepath")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if model.hasGCode {
                        if nextStepsLead { sliceButton(blockerBelow: true) } else { nextSteps }
                        savedNote
                        // Under the buttons it explains, so they stay where the slice put them.
                        if !rebuilt {
                            TipView(firstSliceTip) { _ in learnAboutSlicing() }
                        }
                    }
                }
                if let failure = model.slice.failure {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        Label(failure.message, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.critical)
                        if let advice = failure.advice {
                            Text(advice).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if model.result != nil, model.hasGCode {
            CheckSection(model: model)
        }
    }

    /// - Parameter blockerBelow: Whether the reason it can't slice goes under the button
    ///   (in a card) rather than in the section's footer.
    @ViewBuilder private func sliceButton(blockerBelow: Bool) -> some View {
        // Title and icon as one centred pair: a form otherwise lays a label out as a row,
        // hiding the icon but keeping its space.
        let label = Label(model.result == nil ? "Slice" : "Slice Again", systemImage: "square.stack.3d.up")
            .labelStyle(.titleAndIcon)
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Button { model.startSlice() } label: { label }
                .actionButton(nextStepsLead ? .secondary : .primary, fillsWidth: true)
                .disabled(!model.canSlice)
            if blockerBelow, let blocker = model.sliceBlocker {
                Text(blocker).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var nextSteps: some View {
        ViewThatFits(in: .horizontal) {
            HStack { stepButtons }
            VStack(alignment: .leading) { stepButtons }
        }
        .labelStyle(.titleAndIcon)
    }

    @ViewBuilder private var savedNote: some View {
        if let folder = model.savedFolder {
            Label("Saved in \(folder.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent) › slices",
                  systemImage: "folder")
                .font(.footnote).foregroundStyle(.secondary)
        } else if let error = model.saveError {
            Label("Couldn't save into the project: \(error)", systemImage: "exclamationmark.triangle")
                .font(.footnote).foregroundStyle(Tokens.Color.Status.warning)
        }
    }

    /// Preview (or back to the plate, so the button stays where it was) and Print or Export.
    @ViewBuilder private var stepButtons: some View {
        let previewing = model.mode == .preview
        Button {
            model.mode = previewing ? .prepare : .preview
        } label: {
            Label(previewing ? "Plate" : "Preview", systemImage: previewing ? "cube" : "eye")
        }
        .actionButton(.secondary, fillsWidth: true)
        Button {
            model.showHandOff()
        } label: {
            Label(model.printer == nil ? "Export…" : "Print…", systemImage: model.printer == nil ? "square.and.arrow.up" : "printer")
        }
        .actionButton(.primary, fillsWidth: true)
        .popoverTip(rebuilt ? firstSliceTip : nil, arrowEdge: .top) { _ in learnAboutSlicing() }
    }

    private func learnAboutSlicing() {
        firstSliceTip.invalidate(reason: .actionPerformed)
        openHelp(.slicing)
    }
}

/// What the G-code check found. Failures block Print.
struct CheckSection: View {
    let model: WorkspaceModel

    var body: some View {
        if model.isChecking {
            Section("G-code check") {
                ProgressView("Checking the G-code…")
            }
        } else if let check = model.check {
            Section {
                if check.findings.isEmpty {
                    Label("No problems found", systemImage: "checkmark.seal")
                        .foregroundStyle(Tokens.Color.Status.success)
                }
                ForEach(check.findings.sorted { $0.severity > $1.severity }) { finding in
                    FindingRow(finding: finding)
                }
            } header: {
                Text("G-code check")
            } footer: {
                if !check.isPassing {
                    Text("Printing is blocked until a new slice passes.")
                }
            }
        }
    }
}

struct FindingRow: View {
    let finding: GCodeCheck.Finding

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(finding.message)
                if let line = finding.line {
                    Text("Line \(line)").font(.caption).foregroundStyle(.secondary).monospacedDigit()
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
}

/// The printer, the process and filament profiles, and the settings people change most.
struct ProfilesSection: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        Section {
            LabeledContent("Printer", value: model.printer?.name ?? String(localized: "None (export)"))
            switch model.profilesState {
            case .loading:
                LabeledContent("Profiles") { ProgressView() }
            case .failed(let reason):
                Label(reason, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
            case .loaded:
                if let selection = model.selection {
                    ProfileRow(title: "Process", page: .process,
                               name: model.processChoices.first { $0.id == selection.process }?.name ?? selection.process)
                    ProfileRow(title: "Filament", page: .filament,
                               name: model.filamentChoices.first { $0.id == selection.filament }?.name ?? selection.filament)
                    CommonSettingsRows(model: model)
                }
            }
        } header: {
            Text("Print settings")
        } footer: {
            if model.printer == nil, model.profilesState == .loaded {
                Text("Add a printer in Settings to have its machine chosen for you and to print from here.")
            }
        }
        .disabled(model.isSlicing)
    }
}

/// A profile and its full name, opening the list to choose another.
struct ProfileRow: View {
    let title: LocalizedStringKey
    let page: WorkspaceModel.InspectorPage
    let name: String

    var body: some View {
        NavigationLink(value: page) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(title)
                Text(name).font(.footnote).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// The engine's machine profile, the slicer and the build volume: chosen for the person from
/// the saved printer, so kept out of the way.
struct SlicerDetailRows: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        if model.profilesState == .loaded, let selection = model.selection {
            ProfileRow(title: "Machine", page: .machine, name: model.printerProfile?.name ?? selection.printer)
                .disabled(model.isSlicing)
        }
        LabeledContent("Slicer", value: "\(model.slicer.name) \(model.slicer.version)")
        LabeledContent("Build volume") {
            let v = model.editor.plate.machine.volume.max
            Text("\(Int(v.x)) × \(Int(v.y)) × \(Int(v.z)) mm").monospacedDigit()
        }
    }
}

/// The settings people change most, on top of the process (SlicerKit's common settings,
/// the same in every engine). The first choice keeps the process's own value, and shows it.
struct CommonSettingsRows: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        let process = model.processValues
        Picker("Layer height", selection: $model.settings.layerHeight) {
            Text(Self.fromProcess(process?.layerHeight.map(Self.millimeters))).tag(Double?.none)
            ForEach(Self.layerHeights(nozzle: model.printerProfile?.nozzleDiameter), id: \.self) { h in
                Text(Self.millimeters(h)).tag(Optional(h))
            }
        }
        Picker("Infill", selection: $model.settings.infillDensity) {
            Text(Self.fromProcess(process?.infillDensity.map(Self.percent))).tag(Double?.none)
            ForEach(Self.infillDensities, id: \.self) { d in
                Text(Self.percent(d)).tag(Optional(d))
            }
        }
        Picker("Supports", selection: $model.settings.supports) {
            Text(Self.fromProcess(process?.supports.map(Self.name))).tag(CommonSettings.Supports?.none)
            ForEach(CommonSettings.Supports.allCases, id: \.self) { s in
                Text(Self.name(s)).tag(Optional(s))
            }
        }
        if !model.settings.isEmpty {
            Button("Use the process's settings", systemImage: "arrow.uturn.backward") { model.settings = CommonSettings() }
        }
    }

    /// The choice that keeps the process's value: "0.20 mm (process)", or "Process" until
    /// the engine says what the value is.
    static func fromProcess(_ value: String?) -> String {
        guard let value else { return String(localized: "Process") }
        return String(localized: "\(value) (process)", comment: "A setting's value taken from the process profile")
    }

    static func millimeters(_ h: Double) -> String { h.formatted(.number.precision(.fractionLength(2))) + " mm" }
    static func percent(_ d: Double) -> String { (d / 100).formatted(.percent) }

    static func name(_ supports: CommonSettings.Supports) -> String {
        switch supports {
        case .off: String(localized: "Off", comment: "Supports")
        case .normal: String(localized: "Normal", comment: "Supports")
        case .tree: String(localized: "Tree", comment: "Supports")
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

private extension WorkspaceModel.SliceState {
    /// The message and advice of a failed slice.
    var failure: (message: String, advice: String?)? {
        if case .failed(let message, let advice) = self { (message, advice) } else { nil }
    }
}

/// What comes after the first slice, under Preview and Export. Opening either ends it.
struct FirstSliceTip: Tip {
    static let sliced = Tips.Event(id: "slice.finished")

    var id: String { "workspace.firstSlice" }
    var title: Text { Text("Your first slice") }
    var message: Text? { Text("Preview shows it layer by layer. Print checks the printer first; Export saves the G-code.") }
    var image: Image? { Image(systemName: "square.stack.3d.up") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.sliced) { $0.donations.count >= 1 }]
    }
}
