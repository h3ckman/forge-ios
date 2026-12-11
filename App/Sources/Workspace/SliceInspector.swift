// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

/// Slice, its progress, and its result: the summary, the G-code check, and the way on to
/// Preview and Print. First in the inspector, so the phone's smallest sheet detent shows it.
struct SliceSection: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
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
                sliceButton
            }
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
                    nextSteps
                    // Under the buttons it explains, so they stay where the slice put them.
                    GuideTipView("workspace.firstSlice")
                }
            }
            if case .failed(let message, let advice) = model.slice {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.critical)
                    if let advice {
                        Text(advice).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        if model.result != nil, model.hasGCode {
            CheckSection(model: model)
        }
    }

    @ViewBuilder private var sliceButton: some View {
        Button {
            model.startSlice()
        } label: {
            Label(model.result == nil ? "Slice" : "Slice Again", systemImage: "square.stack.3d.up")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!model.canSlice)
        if let blocker = model.sliceBlocker {
            Text(blocker).font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var nextSteps: some View {
        ViewThatFits(in: .horizontal) {
            HStack { stepButtons }
            VStack(alignment: .leading) { stepButtons }
        }
        .labelStyle(.titleAndIcon)
        if let folder = model.savedFolder {
            Label("Saved in \(folder.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent) › slices",
                  systemImage: "folder")
                .font(.footnote).foregroundStyle(.secondary)
        } else if let error = model.saveError {
            Label("Couldn't save into the project: \(error)", systemImage: "exclamationmark.triangle")
                .font(.footnote).foregroundStyle(Tokens.Color.Status.warning)
        }
    }

    @ViewBuilder private var stepButtons: some View {
        if model.mode == .prepare {
            Button("Preview", systemImage: "eye") { model.mode = .preview }
                .buttonStyle(.bordered)
        }
        Button(model.printer == nil ? "Export…" : "Print…", systemImage: model.printer == nil ? "square.and.arrow.up" : "printer") {
            model.showingHandOff = true
        }
        .buttonStyle(.borderedProminent)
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

/// The printer, and the engine's machine, process and filament profiles.
struct ProfilesSection: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        Section {
            LabeledContent("Printer", value: model.printer?.name ?? String(localized: "None (export)"))
            LabeledContent("Slicer", value: "\(model.slicer.name) \(model.slicer.version)")
            switch model.profilesState {
            case .loading:
                LabeledContent("Profiles") { ProgressView() }
            case .failed(let reason):
                Label(reason, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
            case .loaded:
                if let selection = Binding($model.selection) {
                    Picker("Machine", selection: selection.printer) {
                        ForEach(model.profiles.printers) { Text($0.name).tag($0.id) }
                    }
                    Picker("Process", selection: selection.process) {
                        ForEach(model.processChoices) { Text($0.name).tag($0.id) }
                    }
                    Picker("Filament", selection: selection.filament) {
                        ForEach(model.filamentChoices) { Text($0.name).tag($0.id) }
                    }
                    CommonSettingsRows(model: model)
                }
            }
            LabeledContent("Build volume") {
                let v = model.editor.plate.machine.volume.max
                Text("\(Int(v.x)) × \(Int(v.y)) × \(Int(v.z)) mm").monospacedDigit()
            }
        } header: {
            Text("Printer and profiles")
        } footer: {
            if model.printer == nil, model.profilesState == .loaded {
                Text("Add a printer in Settings to have its machine chosen for you and to print from here.")
            }
        }
        .disabled(model.isSlicing)
    }
}

/// The settings people change most, on top of the process (SlicerKit's common settings,
/// the same in every engine). "Process" keeps the profile's own value.
struct CommonSettingsRows: View {
    @Bindable var model: WorkspaceModel

    var body: some View {
        Picker("Layer height", selection: $model.settings.layerHeight) {
            Text("Process").tag(Double?.none)
            ForEach(Self.layerHeights(nozzle: model.printerProfile?.nozzleDiameter), id: \.self) { h in
                Text(h.formatted(.number.precision(.fractionLength(2))) + " mm").tag(Optional(h))
            }
        }
        Picker("Infill", selection: $model.settings.infillDensity) {
            Text("Process").tag(Double?.none)
            ForEach(Self.infillDensities, id: \.self) { d in
                Text((d / 100).formatted(.percent)).tag(Optional(d))
            }
        }
        Picker("Supports", selection: $model.settings.supports) {
            Text("Process").tag(CommonSettings.Supports?.none)
            Text("Off").tag(Optional(CommonSettings.Supports.off))
            Text("Normal").tag(Optional(CommonSettings.Supports.normal))
            Text("Tree").tag(Optional(CommonSettings.Supports.tree))
        }
        if !model.settings.isEmpty {
            Button("Use the process's settings", systemImage: "arrow.uturn.backward") { model.settings = CommonSettings() }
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
