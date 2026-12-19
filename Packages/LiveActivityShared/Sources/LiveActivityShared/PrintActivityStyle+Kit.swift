// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What the rebuilt activity adds to the state colors: the printer's own look, and
/// temperatures written with their unit.
extension PrintActivityStyle {
    /// The printer's identity color, for its ring and the Dynamic Island's key line; the phase's
    /// color when the activity carries no look.
    static func markColor(_ phase: PrintActivityState.Phase, look: PrintActivityLook?) -> Color {
        look?.identityColor?.color ?? islandColor(phase)
    }

    /// The fraction to draw, 0…1; a finished print is full.
    static func fraction(_ state: PrintActivityState) -> Double {
        state.phase == .finished ? 1 : min(max(state.progress ?? 0, 0), 1)
    }

    /// "214 °C", or "214 / 215 °C" with a target. The extension can't read the person's units
    /// (it has no app group), so temperatures stay in °C, as the payload carries them.
    static func temperature(_ reading: PrintActivityState.Temperature) -> String {
        let style = Measurement<UnitTemperature>.FormatStyle(
            width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
        let actual = Measurement(value: reading.actual, unit: UnitTemperature.celsius)
        guard let target = reading.target, target > 0 else { return actual.formatted(style) }
        let number = reading.actual.formatted(.number.precision(.fractionLength(0)))
        return "\(number) / \(Measurement(value: target, unit: UnitTemperature.celsius).formatted(style))"
    }

    /// How near a heater is to its target, for its heat-scale color; against `scale` when it's off.
    static func heat(_ reading: PrintActivityState.Temperature, scale: Double) -> Double {
        let top = reading.target.flatMap { $0 > 0 ? $0 : nil } ?? scale
        return min(max(reading.actual / top, 0), 1)
    }
}
