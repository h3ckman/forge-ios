// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// Forge's tips: the symbol, a short title and message, and a close button, in a few lines,
/// with an action as one link row under a divider (`docs/conventions/ui.md` rule 27). A tip sits
/// beside or over the thing it explains, so it stays small enough to leave that thing in view.
public struct CompactTipViewStyle: TipViewStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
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
        .background(Backdrop.groupedSurface, in: RoundedRectangle(cornerRadius: Tokens.Radius.l))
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
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                configuration.tip.invalidate(reason: .tipClosed)
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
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
    /// Forge's compact look for TipKit's tips: rows on iOS's grouped surface, the card radius,
    /// and symbols and buttons in the app's accent. Apply once at the root. TipKit's own look is
    /// the native default; this one keeps a tip small enough to leave its control in view.
    func forgeTipStyle() -> some View {
        tipViewStyle(.compact)
            .tipBackground(Backdrop.groupedSurface)
            .tipCornerRadius(Tokens.Radius.l)
            .tipImageStyle(.tint)
    }
}

public extension TipViewStyle where Self == CompactTipViewStyle {
    /// Forge's compact tip: `.tipViewStyle(.compact)`. `forgeTipStyle()` sets it with its background,
    /// radius and image style.
    static var compact: CompactTipViewStyle { CompactTipViewStyle() }
}
