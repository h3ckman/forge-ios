// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// The accessory's words, apart from the view so tests can read them.
enum PrintStatusAccessoryText {
    /// "42% · 1 hr, 12 min", "Paused · 42%", or "Finished".
    static func detail(state: JobState?, progress: Double?, timeLeft: TimeInterval?) -> String {
        if state == .complete { return String(localized: "Finished") }
        let percent = (progress ?? 0).formatted(.percent.precision(.fractionLength(0)))
        if state == .paused { return String(localized: "Paused · \(percent)") }
        guard let timeLeft else { return percent }
        let left = Duration.seconds(timeLeft).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
        return "\(percent) · \(left)"
    }

    /// The percent, or "Finished".
    static func inline(state: JobState?, progress: Double?) -> String {
        state == .complete ? String(localized: "Finished") : (progress ?? 0).formatted(.percent.precision(.fractionLength(0)))
    }
}
