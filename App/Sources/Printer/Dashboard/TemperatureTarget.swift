// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// What the temperature sheet edits: one heater's target, in the unit the person reads, with
/// the presets and the limit for its kind. Off is 0 °C.
struct TemperatureTarget: Equatable {
    /// A preset's name and its temperature in degrees Celsius.
    struct Preset: Equatable, Identifiable {
        let name: String
        let celsius: Double
        var id: String { name }
    }

    let role: HeaterRole
    /// The heater's target now, in degrees Celsius; 0 when it's off.
    let currentCelsius: Double
    let maximumCelsius: Double
    let units: DisplayUnits
    /// The value in the field, in the shown unit.
    var displayed: Double

    init(heater: Heater, units: DisplayUnits) {
        role = heater.role
        currentCelsius = max(0, heater.target ?? 0)
        maximumCelsius = heater.maximumCelsius
        self.units = units
        displayed = units.displayed(celsius: currentCelsius)
    }

    /// The field's range in the shown unit: off up to the heater's limit.
    var range: ClosedRange<Double> { units.displayed(celsius: 0)...units.displayed(celsius: maximumCelsius) }

    /// The value for the printer, in whole degrees Celsius.
    var celsius: Double { units.celsius(fromDisplayed: displayed).rounded() }

    var isValid: Bool { celsius >= 0 && celsius <= maximumCelsius }
    var hasChanges: Bool { celsius != currentCelsius.rounded() }
    /// The sheet's check fills only for a valid, changed target (an editor, UI-17).
    var canApply: Bool { isValid && hasChanges }

    /// Off, and the tuned first-layer temperatures for PLA+ and PETG (nozzle, then bed).
    var presets: [Preset] {
        let off = Preset(name: String(localized: "Off"), celsius: 0)
        switch role {
        case .nozzle: return [off, Preset(name: "PLA+", celsius: 205), Preset(name: "PETG", celsius: 235)]
        case .bed: return [off, Preset(name: "PLA+", celsius: 65), Preset(name: "PETG", celsius: 80)]
        case .chamber, .other: return [off]
        }
    }

    func isChosen(_ preset: Preset) -> Bool { celsius == preset.celsius }

    mutating func choose(_ preset: Preset) { displayed = units.displayed(celsius: preset.celsius) }
}
