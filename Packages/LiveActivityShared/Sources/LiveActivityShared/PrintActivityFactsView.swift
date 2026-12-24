// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The line under the bar: the percent (when the big answer is the countdown) and the layer,
/// then when it should be done. The end time moves under the rest when the line doesn't fit.
struct PrintActivityFactsView: View {
    let state: PrintActivityState
    @Environment(\.printActivityNow) private var fixedNow

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.s) {
                progress
                Spacer(minLength: Tokens.Spacing.s)
                EndTimeText(state: state)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                progress
                EndTimeText(state: state)
            }
        }
        .monospacedDigit()
    }

    private var progress: some View {
        HStack(spacing: Tokens.Spacing.xs) {
            if PrintActivityAnswerView.countsDown(state, now: fixedNow ?? .now) {
                PercentText(progress: state.progress)
                if state.layer != nil { Text(verbatim: "·").accessibilityHidden(true) }
            }
            LayerText(state: state)
        }
    }
}
