// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// Forge's tips: the symbol, a short title and message, and a close button, in a few lines,
/// with an action as one link row under a divider (`docs/ui-rules.md` rule 27). A tip sits
/// beside or over the thing it explains, so it stays small enough to leave that thing in view.
struct CompactTipViewStyle: TipViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content(configuration)
            if !configuration.actions.isEmpty {
                Divider()
                ForEach(configuration.actions) { action in
                    Button(action: action.handler) {
                        HStack {
                            action.label()
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .font(.subheadline)
                        .frame(minHeight: Tokens.Size.hitTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.horizontal, Tokens.Spacing.m)
            }
        }
        // A custom style draws its own card: TipKit's `tipBackground` isn't applied to it.
        .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.l))
    }

    private func content(_ configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
            configuration.image?
                .font(.body)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                configuration.title?
                    .font(.subheadline.weight(.semibold))
                configuration.message?
                    .font(.footnote)
                    .foregroundStyle(Tokens.Color.Text.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                configuration.tip.invalidate(reason: .tipClosed)
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tokens.Color.Text.secondary)
                    // A 44-point target (rule 43) that doesn't make the tip taller.
                    .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                    .contentShape(Rectangle())
                    .padding(.vertical, -Tokens.Spacing.m)
                    .padding(.trailing, -Tokens.Spacing.s)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Close tip", bundle: .module, comment: "Tips: close button"))
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
    }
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
}
