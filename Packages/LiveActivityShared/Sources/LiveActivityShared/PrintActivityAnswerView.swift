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

    /// What the countdown reads at `now`: hours, minutes and seconds left, as the live one draws them.
    static func frozenCountdown(from now: Date, to end: Date) -> String {
        let left = Duration.seconds(max(0, end.timeIntervalSince(now)).rounded())
        return left.formatted(.time(pattern: left >= .seconds(3_600) ? .hourMinuteSecond : .minuteSecond))
    }

    var body: some View {
        let now = fixedNow ?? .now
        if Self.countsDown(state, now: now), let end = state.endDate {
            CountdownText(end: end)
        } else {
            PercentText(progress: PrintActivityStyle.fraction(state))
        }
    }
}

/// The live countdown to `end`; with a fixed clock (`\.printActivityNow`), the time left at it,
/// still. A timer paused at a date before today would draw as finished.
struct CountdownText: View {
    let end: Date
    @Environment(\.printActivityNow) private var fixedNow

    var body: some View {
        Group {
            if let fixedNow {
                Text(verbatim: PrintActivityAnswerView.frozenCountdown(from: fixedNow, to: end))
            } else {
                Text(timerInterval: Date.now...end, countsDown: true)
            }
        }
        .monospacedDigit()
    }
}

extension EnvironmentValues {
    /// The time the Live Activity's countdown counts from: nil reads the clock, as the system's
    /// Live Activities always do; snapshot tests fix it (with `\.timeZone`).
    @Entry var printActivityNow: Date?
}
