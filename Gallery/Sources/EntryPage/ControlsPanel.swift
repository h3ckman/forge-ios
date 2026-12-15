// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// An entry's own controls (Storybook's "knobs") and the stage's backdrop. On iPad it's the
/// inspector; on iPhone a sheet at a medium detent, with the stage still touchable behind it.
struct ControlsPanel: View {
    let entry: GalleryEntry
    @Binding var values: ControlValues
    @Binding var sizing: StageSizing
    @Binding var backdrop: BackdropKind
    let close: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                if entry.controls.isEmpty {
                    Section {
                        Text("This entry has no controls of its own. Its variants and states are under the stage.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("Controls") {
                        ForEach(entry.controls) { control in
                            row(control).accessibilityIdentifier(GalleryID.control(entry.id, control.id))
                        }
                    }
                }
                if !entry.stage.isScreen {
                    StageSizingControls(sizing: $sizing, stress: stress) {
                        sizing = StageSizing()
                        values = ControlValues()
                    }
                }
                Section {
                    Picker(selection: $backdrop) {
                        ForEach(BackdropKind.allCases) { kind in
                            Label { Text(kind.name) } icon: { Image(systemName: kind.systemImage) }.tag(kind)
                        }
                    } label: {
                        Label("Backdrop", systemImage: "photo.on.rectangle")
                    }
                } footer: {
                    Text("Glass and overlays have to be judged over real content.")
                }
                if !values.isEmpty {
                    Section {
                        Button("Reset Controls", systemImage: "arrow.counterclockwise") { values = ControlValues() }
                    }
                }
            }
            .navigationTitle("Controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark", action: close)
                }
            }
        }
    }

    /// Stress: the size controls' worst, plus the longest text and the most items the entry has.
    private func stress() {
        sizing = .stress
        if entry.controls.contains(where: { $0.id == EntryControl.textLength.id }) {
            values[EntryControl.textLength.id] = .choice(TextLength.stress.rawValue)
        }
        if entry.controls.contains(where: { $0.id == EntryControl.items.id }) {
            values[EntryControl.items.id] = .choice("500")
        }
    }

    @ViewBuilder private func row(_ control: EntryControl) -> some View {
        let context = EntryContext(entry: entry.id, variant: "", state: .full, controls: entry.controls, values: values, sample: .english)
        switch control.kind {
        case .toggle:
            Toggle(isOn: Binding(get: { context.flag(control.id) }, set: { values[control.id] = .flag($0) })) {
                Text(control.name)
            }
        case .choice(let options, _):
            let picker = Picker(selection: Binding(get: { context.choice(control.id) }, set: { values[control.id] = .choice($0) })) {
                ForEach(options, id: \.self) { Text(verbatim: $0).tag($0) }
            } label: {
                Text(control.name)
            }
            // A few short options switch instantly as segments; more go in a menu (rule 20).
            if options.count <= 3 {
                VStack(alignment: .leading) {
                    Text(control.name)
                    picker.pickerStyle(.segmented).labelsHidden()
                }
            } else {
                picker.pickerStyle(.menu)
            }
        case .count(let range, _):
            Stepper(value: Binding(get: { context.count(control.id) }, set: { values[control.id] = .count($0) }), in: range) {
                LabeledContent { Text(context.count(control.id), format: .number) } label: { Text(control.name) }
            }
        }
    }
}

