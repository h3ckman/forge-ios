// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A picture tile, for choices you see rather than read (rule 20: picture cards): a preset, a
/// motif, a piece of art, a complexion. The label is the tile, ringed in the tint with a check when
/// selected, dimmed while pressed. The label is the tile; clip it to `Tokens.Radius.m` or the
/// radius given.
public struct TileButtonStyle: ButtonStyle {
    private let isSelected: Bool
    private let cornerRadius: Double

    public init(isSelected: Bool, cornerRadius: Double = Tokens.Radius.m) {
        self.isSelected = isSelected
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: StyleMetrics.selectionWidth)
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .tint)
                        .padding(Tokens.Spacing.xs)
                        .accessibilityHidden(true)
                }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect(cornerRadius: cornerRadius))
    }
}

public extension ButtonStyle where Self == TileButtonStyle {
    /// A picture tile, ringed and checked when selected.
    static func tile(selected: Bool, cornerRadius: Double = Tokens.Radius.m) -> TileButtonStyle {
        TileButtonStyle(isSelected: selected, cornerRadius: cornerRadius)
    }
}

/// A row in a grouped card, the way a list row behaves: full width, at least 44 points tall, and
/// highlighted with iOS's fill while it's pressed.
public struct LinkRowButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget, alignment: .leading)
            .contentShape(.rect)
            .background(configuration.isPressed ? AnyShapeStyle(.fill) : AnyShapeStyle(.clear))
    }
}

public extension ButtonStyle where Self == LinkRowButtonStyle {
    /// A row in a grouped card that behaves like a list row: `.buttonStyle(.linkRow)`.
    static var linkRow: LinkRowButtonStyle { LinkRowButtonStyle() }
}
