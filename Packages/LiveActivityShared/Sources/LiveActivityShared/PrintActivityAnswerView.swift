// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The activity's big answer: the live countdown while printing toward a known end, the
/// percent done otherwise.
struct PrintActivityAnswerView: View {
    let state: PrintActivityState

    /// True when the answer is the countdown, so the percent shows elsewhere.
    static func countsDown(_ state: PrintActivityState) -> Bool {
        guard state.phase == .printing, let end = state.endDate else { return false }
        return end > .now
    }

    var body: some View {
        if Self.countsDown(state), let end = state.endDate {
            Text(timerInterval: Date.now...end, countsDown: true)
                .monospacedDigit()
        } else {
            PercentText(progress: PrintActivityStyle.fraction(state))
        }
    }
}
