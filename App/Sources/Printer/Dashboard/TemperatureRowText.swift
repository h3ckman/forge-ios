// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// A heater's reading as its row says it, in the person's unit: "209 °C / 210 °C", "31 °C / Off".
enum TemperatureRowText {
    static func reading(_ heater: Heater, units: DisplayUnits) -> String {
        let actual = heater.actual.map(units.temperature) ?? "–"
        return "\(actual) / \(target(heater, units: units))"
    }

    /// "210 °C", or "Off" for a heater with no target.
    static func target(_ heater: Heater, units: DisplayUnits) -> String {
        guard let target = heater.target, target > 0 else { return String(localized: "Off") }
        return units.temperature(target)
    }
}
