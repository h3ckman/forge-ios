// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// Forge's tips: the symbol, a short title and message, the buttons as small links under
/// the text, and a close button, in a few lines. A tip sits beside or over the thing it
/// explains, so it stays small enough to leave that thing in view.
struct CompactTipViewStyle: TipViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
            configuration.image?
                .font(.body)
                .foregroundStyle(Tokens.Color.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                configuration.title?
                    .font(.subheadline.weight(.semibold))
                configuration.message?
                    .font(.footnote)
                    .foregroundStyle(Tokens.Color.Text.secondary)
                if !configuration.actions.isEmpty {
                    HStack(spacing: Tokens.Spacing.m) {
                        ForEach(configuration.actions) { action in
                            Button(action: action.handler) { action.label() }
                                .font(.footnote.weight(.semibold))
                                .buttonStyle(.borderless)
                        }
                    }
                    .padding(.top, Tokens.Spacing.xxs)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                configuration.tip.invalidate(reason: .tipClosed)
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tokens.Color.Text.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Close tip", bundle: .module, comment: "Tips: close button"))
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        // A custom style draws its own card: TipKit's `tipBackground` isn't applied to it.
        .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.l))
        .modifier(SpacingBelow())
    }

    /// Drawn only while the tip shows, so a closed tip leaves no space.
    private struct SpacingBelow: ViewModifier {
        @Environment(\.tipSpacingBelow) private var spacing
        func body(content: Content) -> some View { content.padding(.bottom, spacing) }
    }
}

extension EnvironmentValues {
    @Entry var tipSpacingBelow: CGFloat = 0
}

public extension View {
    /// Forge's look for TipKit's tips: compact rows on the surface color, the card radius,
    /// accent symbols and buttons. Apply once at the root.
    func forgeTipStyle() -> some View {
        tipViewStyle(CompactTipViewStyle())
            .tipBackground(Tokens.Color.surface)
            .tipCornerRadius(Tokens.Radius.l)
            .tipImageStyle(Tokens.Color.accent)
    }

    /// Space under the tips inside this view while they show, for a tip at the top of a stack
    /// with no spacing of its own, so a closed tip leaves no gap.
    func tipSpacingBelow(_ spacing: CGFloat) -> some View {
        environment(\.tipSpacingBelow, spacing)
    }
}
