// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import ActivityKit
import ForgeUI
import SwiftUI
import WidgetKit

extension PrintActivityWidget {
    /// The rebuilt Dynamic Island, drawn when the activity's `usesKitLook` is on. Compact and
    /// minimal lead with the progress ring in the printer's color; expanded enlarges them: the
    /// phase and percent leading, the printer and time left trailing, the file in the center, and
    /// the bar with one line under it. The key line takes the printer's color. Nothing moves on
    /// its own: no continuous symbol effects.
    static func kitIsland(_ context: ActivityViewContext<PrintActivityAttributes>) -> DynamicIsland {
        let state = context.state
        let info = context.attributes.info
        let look = context.attributes.look
        let color = PrintActivityStyle.markColor(state.phase, look: look)
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    PrintPhaseBadgeView(phase: state.phase)
                    PercentText(progress: PrintActivityStyle.fraction(state))
                        .font(.title2.weight(.semibold))
                }
            }
            DynamicIslandExpandedRegion(.trailing) {
                VStack(alignment: .trailing, spacing: Tokens.Spacing.xs) {
                    HStack(spacing: Tokens.Spacing.xs) {
                        if let identity = look?.identityColor { IdentityDot(identity) }
                        Text(info.printerName).lineLimit(1)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    TimeLeftText(state: state)
                        .font(.title2.weight(.semibold))
                }
            }
            DynamicIslandExpandedRegion(.center) {
                Text(info.shortFile)
                    .font(.headline)
                    .lineLimit(1)
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ProgressView(value: PrintActivityStyle.fraction(state))
                        .tint(PrintActivityStyle.color(state.phase))
                        .opacity(context.isStale ? 0.6 : 1)
                        .accessibilityLabel(Text("Progress", bundle: .module, comment: "Live Activity: the progress bar"))
                    bottomLine(state: state, isStale: context.isStale)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } compactLeading: {
            PrintActivityRingView(state: state, look: look)
        } compactTrailing: {
            PrintActivityAnswerView(state: state)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .frame(maxWidth: Tokens.Spacing.xxxl + Tokens.Spacing.s)
        } minimal: {
            PrintActivityRingView(state: state, look: look)
        }
        .keylineTint(color)
        .widgetURL(PrintActivityLinks.printer)
    }

    /// The expanded island's one line: the stale note, the printer's message, or the layer and
    /// the heaters, as today's island has them.
    @ViewBuilder private static func bottomLine(state: PrintActivityState, isStale: Bool) -> some View {
        if isStale {
            Label {
                Text("Not up to date. Open Thingforge to check.", bundle: .module,
                     comment: "Live Activity: shown once the activity is out of date")
            } icon: {
                Image(systemName: "clock.badge.exclamationmark")
            }
        } else if let message = state.message, state.phase != .printing {
            Label {
                Text(message)
            } icon: {
                Image(systemName: PrintActivityStyle.symbol(state.phase))
            }
        } else {
            HStack {
                LayerText(state: state)
                Spacer(minLength: Tokens.Spacing.s)
                PrintActivityHeatersView(state: state)
            }
            .monospacedDigit()
        }
    }
}
#endif
