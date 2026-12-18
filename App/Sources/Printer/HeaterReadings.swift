// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// The last minute of each heater's temperatures, in degrees Celsius, for the Printer tab's
/// chart. Snapshots can arrive many times a second; this keeps at most one reading a second.
struct HeaterReadings: Equatable {
    static let capacity = 60

    private(set) var values: [Heater.ID: [Double]] = [:]
    private var lastRecorded: Date?

    /// Adds each heater's current temperature, unless the last reading was under a second ago.
    mutating func record(_ heaters: [Heater], at date: Date) {
        if let lastRecorded, date.timeIntervalSince(lastRecorded) < 1 { return }
        lastRecorded = date
        for heater in heaters {
            guard let actual = heater.actual else { continue }
            var series = values[heater.id, default: []]
            series.append(actual)
            if series.count > Self.capacity { series.removeFirst(series.count - Self.capacity) }
            values[heater.id] = series
        }
    }

    /// Oldest first.
    func readings(of id: Heater.ID) -> [Double] { values[id] ?? [] }
}
