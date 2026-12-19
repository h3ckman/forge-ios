// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The print's progress as a small ring in the printer's color, with the phase's symbol inside:
/// the compact island's leading end and the minimal island. One piece of information, which
/// updates, as the HIG asks of those presentations; the symbol says the phase without color.
struct PrintActivityRingView: View {
    let state: PrintActivityState
    let look: PrintActivityLook?

    var body: some View {
        let color = PrintActivityStyle.markColor(state.phase, look: look)
        ZStack {
            ProgressView(value: PrintActivityStyle.fraction(state))
                .progressViewStyle(.ring(tint: color, lineWidth: Tokens.Spacing.xxs + 1))
            Image(systemName: PrintActivityStyle.symbol(state.phase))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
        }
        .frame(width: Tokens.Spacing.xl, height: Tokens.Spacing.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(PrintActivityStyle.title(state.phase)))
        .accessibilityValue(Text(PrintActivityStyle.fraction(state), format: .percent.precision(.fractionLength(0))))
    }
}
