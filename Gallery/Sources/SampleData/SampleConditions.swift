// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SwiftUI

/// The conditions the sample data is shown under, set in the Environment sheet: how much of it
/// there is, its units, the region its numbers and dates are formatted for, and whether the
/// printers are reachable. Entries read it through `EntryContext` (`context.printers`,
/// `context.temperature(215)`); other views read `\.sampleConditions`.
struct SampleConditions: Sendable, Equatable {
    var density = SampleDensity.typical
    var length = LengthUnit.millimeters
    var temperature = TemperatureUnit.celsius
    /// nil formats for the device's region.
    var region: Locale?
    var offline = false

    var locale: Locale { region ?? .autoupdatingCurrent }

    /// A temperature given in °C, in the chosen unit: "215 °C", "419 °F".
    func temperature(_ celsius: Double) -> String {
        let measurement = Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: temperature.unit)
        return measurement.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                                  numberFormatStyle: .number.precision(.fractionLength(0))).locale(locale))
    }

    /// A length given in millimeters, in the chosen unit: "0.20 mm", "0.008 in". Inches carry two
    /// more decimals, since one is 25.4 mm.
    func length(_ millimeters: Double, fractionDigits: Int = 1) -> String {
        let measurement = Measurement(value: millimeters, unit: UnitLength.millimeters).converted(to: length.unit)
        let digits = length == .inches ? fractionDigits + 2 : fractionDigits
        return measurement.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                                  numberFormatStyle: .number.precision(.fractionLength(digits))).locale(locale))
    }

    /// A plain number in the region's format: "1,234.5", "1.234,5".
    func number(_ value: Double, fractionDigits: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(fractionDigits)).locale(locale))
    }

    /// A sample date ("2026-12-12") in the region's short numeric format: "12/12/2026", "12.12.2026".
    func date(_ iso: String) -> String {
        guard let date = Samples.date(iso) else { return iso }
        return date.formatted(Date.FormatStyle(date: .numeric, time: .omitted).locale(locale))
    }

    /// A sample time of day, in the region's format: "2:45 PM", "14:45".
    func time(hour: Int, minute: Int) -> String {
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 15, hour: hour, minute: minute)) ?? .now
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale))
    }
}

/// How much sample data there is: none, a few, or more than fits.
enum SampleDensity: String, CaseIterable, Identifiable, Sendable {
    case empty, typical, busy
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .empty: "Empty"
        case .typical: "Typical"
        case .busy: "Busy"
        }
    }

    /// The count an entry with the Items control shows until the control is changed.
    var itemCount: Int {
        switch self {
        case .empty: 0
        case .typical: 3
        case .busy: 50
        }
    }
}

enum LengthUnit: String, CaseIterable, Identifiable, Sendable {
    case millimeters, inches
    var id: String { rawValue }
    var name: LocalizedStringResource { self == .millimeters ? "mm" : "in" }
    var unit: UnitLength { self == .millimeters ? .millimeters : .inches }
}

enum TemperatureUnit: String, CaseIterable, Identifiable, Sendable {
    case celsius, fahrenheit
    var id: String { rawValue }
    var name: LocalizedStringResource { self == .celsius ? "°C" : "°F" }
    var unit: UnitTemperature { self == .celsius ? .celsius : .fahrenheit }
}

/// The Region formats switch: a region whose numbers, dates and times differ from the others.
/// Each is English-language, so only the formats change, never the Gallery's own words.
enum SampleRegion: String, CaseIterable, Identifiable, Sendable {
    case device, unitedStates, unitedKingdom, germany, india
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .device: "Device"
        case .unitedStates: "United States"
        case .unitedKingdom: "United Kingdom"
        case .germany: "Germany"
        case .india: "India"
        }
    }

    var shortName: String {
        switch self {
        case .device: ""
        case .unitedStates: "US"
        case .unitedKingdom: "UK"
        case .germany: "DE"
        case .india: "IN"
        }
    }

    /// What sets it apart, for the sheet.
    var note: LocalizedStringResource {
        switch self {
        case .device: "As the device has it"
        case .unitedStates: "12-hour, month first, 1,234.5"
        case .unitedKingdom: "24-hour, day first, 1,234.5"
        case .germany: "24-hour, 15.12.2026, 1.234,5"
        case .india: "12-hour, 12,34,567.5"
        }
    }

    var locale: Locale? {
        switch self {
        case .device: nil
        case .unitedStates: Locale(identifier: "en_US")
        case .unitedKingdom: Locale(identifier: "en_GB")
        case .germany: Locale(identifier: "en_DE")
        case .india: Locale(identifier: "en_IN")
        }
    }
}

extension EnvironmentValues {
    /// The sample data's conditions from the Environment sheet; entries read them through
    /// `EntryContext.conditions`.
    @Entry var sampleConditions = SampleConditions()
}
