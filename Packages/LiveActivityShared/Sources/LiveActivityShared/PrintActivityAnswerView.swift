// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The activity's big answer: the live countdown while printing toward a known end, the
/// percent done otherwise.
struct PrintActivityAnswerView: View {
    let state: PrintActivityState
    @Environment(\.printActivityNow) private var fixedNow

    /// True when the answer is the countdown, so the percent shows elsewhere.
    static func countsDown(_ state: PrintActivityState, now: Date) -> Bool {
        guard state.phase == .printing, let end = state.endDate else { return false }
        return end > now
    }

    var body: some View {
        let now = fixedNow ?? .now
        if Self.countsDown(state, now: now), let end = state.endDate {
            // A fixed clock pauses the countdown at it, so a picture of it doesn't tick.
            Text(timerInterval: now...end, pauseTime: fixedNow, countsDown: true)
                .monospacedDigit()
        } else {
            PercentText(progress: PrintActivityStyle.fraction(state))
        }
    }
}

extension EnvironmentValues {
    /// The time the Live Activity's countdown counts from: nil reads the clock, as the system's
    /// Live Activities always do; snapshot tests fix it (with `\.timeZone`).
    @Entry var printActivityNow: Date?
}
