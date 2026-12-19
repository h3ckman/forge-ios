// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Formats temperatures and lengths in the units the person chose. Values come in as the
/// printer and the model keep them, degrees Celsius and millimeters.
struct DisplayUnits: Equatable, Sendable {
    var temperature: TemperatureChoice = .automatic
    var length: LengthChoice = .automatic
    var locale: Locale = .autoupdatingCurrent

    /// The unit temperatures show in, with Automatic resolved for the region.
    var temperatureUnit: UnitTemperature {
        switch temperature {
        case .celsius: .celsius
        case .fahrenheit: .fahrenheit
        case .automatic:
            Measurement(value: 0, unit: UnitTemperature.celsius)
                .formatted(.measurement(width: .narrow, usage: .weather).locale(locale))
                .contains("F") ? .fahrenheit : .celsius
        }
    }

    /// The unit lengths show in, with Automatic resolved for the region.
    var lengthUnit: UnitLength {
        switch length {
        case .millimeters: .millimeters
        case .inches: .inches
        case .automatic: locale.measurementSystem == .us ? .inches : .millimeters
        }
    }

    /// A temperature in the shown unit, as a number for a field or a chart.
    func displayed(celsius: Double) -> Double {
        Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: temperatureUnit).value
    }

    /// A shown temperature back in degrees Celsius, for the printer.
    func celsius(fromDisplayed value: Double) -> Double {
        Measurement(value: value, unit: temperatureUnit).converted(to: .celsius).value
    }

    /// "215 °C" or "419 °F", in whole degrees.
    func temperature(_ celsius: Double) -> String {
        Measurement(value: displayed(celsius: celsius), unit: temperatureUnit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
                .locale(locale))
    }

    /// "°C" or "°F", for a field's unit.
    var temperatureSymbol: String { temperatureUnit.symbol }

    /// "20 mm" or "0.79 in".
    func length(_ millimeters: Double) -> String {
        let unit = lengthUnit
        let value = Measurement(value: millimeters, unit: UnitLength.millimeters).converted(to: unit)
        let digits = unit == .inches ? 0...2 : 0...1
        return value.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                            numberFormatStyle: .number.precision(.fractionLength(digits))).locale(locale))
    }
}

extension EnvironmentValues {
    /// The units the person chose, set at the root by `appPreferences()`.
    @Entry var displayUnits = DisplayUnits()
}
