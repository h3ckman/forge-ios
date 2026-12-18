// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Which unit temperatures show in. Automatic follows the person's region and its
/// temperature setting, as Apple's own apps do; printers always work in degrees Celsius.
enum TemperatureChoice: String, CaseIterable, Identifiable {
    case automatic, celsius, fahrenheit

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .automatic: "Automatic"
        case .celsius: "Celsius (°C)"
        case .fahrenheit: "Fahrenheit (°F)"
        }
    }
}
