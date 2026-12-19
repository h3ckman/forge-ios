// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The rebuilt Lock Screen (and StandBy, Watch and CarPlay) presentation, drawn when the
/// activity's `usesKitLook` is on: the printer named in its own color with the phase beside it,
/// the file and the big answer, the bar, then the facts. Laid out for the Lock Screen's
/// 160 points: two lines of facts, the last one giving way to the stale note.
public struct PrintActivityLockScreenView: View {
    let attributes: PrintActivityAttributes
    let state: PrintActivityState
    let isStale: Bool

    public init(attributes: PrintActivityAttributes, state: PrintActivityState, isStale: Bool = false) {
        self.attributes = attributes
        self.state = state
        self.isStale = isStale
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            header
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                progress
            }
            note
        }
        // The HIG's Lock Screen margin, 14 points.
        .padding(Tokens.Spacing.m + Tokens.Spacing.xxs)
        // The system cuts a Lock Screen activity at 160 points; its text stops where it still fits.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The file and the big answer, the bar, and the facts under it.
    @ViewBuilder private var progress: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
            Text(attributes.info.shortFile)
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: Tokens.Spacing.s)
            PrintActivityAnswerView(state: state)
                .font(.headline)
        }
        .accessibilityElement(children: .combine)
        ProgressView(value: PrintActivityStyle.fraction(state))
            .tint(PrintActivityStyle.color(state.phase))
            .opacity(isStale ? 0.6 : 1)
            .accessibilityLabel(Text("Progress", bundle: .module, comment: "Live Activity: the progress bar"))
        PrintActivityFactsView(state: state)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var header: some View {
        HStack(spacing: Tokens.Spacing.s) {
            if let color = attributes.look?.identityColor {
                IdentityBadge(color: color, symbol: attributes.look?.symbol ?? "printer.fill", size: .small)
            }
            Text(attributes.info.printerName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: Tokens.Spacing.s)
            PrintPhaseBadgeView(phase: state.phase)
        }
        .accessibilityElement(children: .combine)
    }

    /// The stale note, the printer's message, or the heaters, in that order.
    @ViewBuilder private var note: some View {
        if isStale {
            Label {
                Text("Not up to date. Open Thingforge to check.", bundle: .module,
                     comment: "Live Activity: shown once the activity is out of date")
            } icon: {
                Image(systemName: "clock.badge.exclamationmark")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        } else if let message = state.message, state.phase != .printing {
            Label {
                Text(message).lineLimit(2)
            } icon: {
                Image(systemName: PrintActivityStyle.symbol(state.phase))
            }
            .font(.caption)
            .foregroundStyle(state.phase == .failed ? AnyShapeStyle(PrintActivityStyle.color(.failed)) : AnyShapeStyle(.secondary))
        } else {
            PrintActivityHeatersView(state: state)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
