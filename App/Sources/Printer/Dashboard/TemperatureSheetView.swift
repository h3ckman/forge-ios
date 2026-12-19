// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Sets one heater's target by keypad, stepper or preset: no free slider (UX review). An
/// editor (UI-16, 17): X leading, the check trailing and gray until the target is valid and
/// changed. The value is in the person's unit and goes to the printer in degrees Celsius.
struct TemperatureSheetView: View {
    let title: String
    /// Sets the target, in degrees Celsius.
    let apply: (Double) -> Void
    @State private var target: TemperatureTarget
    @Environment(\.dismiss) private var dismiss

    init(heater: Heater, title: String, units: DisplayUnits, apply: @escaping (Double) -> Void) {
        self.title = title
        self.apply = apply
        _target = State(initialValue: TemperatureTarget(heater: heater, units: units))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NumberEntry(Text("Target"), value: $target.displayed, in: target.range, step: 1,
                                unit: target.units.temperatureSymbol)
                } footer: {
                    Text("Off turns the heater off. Up to \(target.units.temperature(target.maximumCelsius)).")
                }
                Section("Presets") {
                    FlowLayout {
                        ForEach(target.presets) { preset in
                            Toggle(isOn: Binding(get: { target.isChosen(preset) }, set: { if $0 { target.choose(preset) } })) {
                                Text(label(for: preset))
                            }
                            .toggleStyle(.chip)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        apply(target.celsius)
                        dismiss()
                    }
                    .disabled(!target.canApply)
                    .accessibilityIdentifier("printer.temperature.set")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// "Off", or the preset's name and temperature: "PLA+ 205 °C".
    private func label(for preset: TemperatureTarget.Preset) -> String {
        preset.celsius > 0 ? "\(preset.name) \(target.units.temperature(preset.celsius))" : preset.name
    }
}
