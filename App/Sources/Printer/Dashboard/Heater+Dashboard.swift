// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// How the Printer tab names, draws and limits a heater.
extension Heater {
    /// "Hotend", "Hotend 2" when there are several, "Bed", "Chamber", or the host's own name.
    func title(among heaters: [Heater]) -> String {
        let nozzles = heaters.filter { if case .nozzle = $0.role { true } else { false } }.count
        switch role {
        case .nozzle(let n): return nozzles > 1 ? String(localized: "Hotend \(n + 1)") : String(localized: "Hotend")
        case .bed: return String(localized: "Bed")
        case .chamber: return String(localized: "Chamber")
        case .other(let name): return name.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    var systemImage: String {
        switch role {
        case .nozzle: "flame.fill"
        case .bed: "square.3.layers.3d.bottom.filled"
        case .chamber: "cube.transparent"
        case .other: "thermometer.medium"
        }
    }

    /// The highest target the app sets, in degrees Celsius.
    var maximumCelsius: Double {
        switch role {
        case .nozzle: 270
        case .bed: 120
        case .chamber: 70
        case .other: 120
        }
    }

    /// The temperature a gauge fills toward: the target while there is one, else the maximum.
    var scaleCelsius: Double {
        if let target, target > 0 { return target }
        return maximumCelsius
    }

    /// How warm it is against its scale, 0 to 1, for the heat scale's color.
    var heatFraction: Double { min(max((actual ?? 0) / scaleCelsius, 0), 1) }
}
