// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A picture tile, for choices you see rather than read (rule 20: picture cards): a preset, a
/// motif, a piece of art, a card you choose. The label is the tile, ringed in the tint with a
/// check when selected, dimmed while pressed, and selected for VoiceOver. Clip it to
/// `Tokens.Radius.m` or the radius given.
public struct TileButtonStyle: ButtonStyle {
    private let isSelected: Bool
    private let cornerRadius: Double

    public init(isSelected: Bool, cornerRadius: Double = Tokens.Radius.m) {
        self.isSelected = isSelected
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        // One element for the label, so VoiceOver keeps its words and the selected trait beside
        // the ring and the check, which it doesn't read.
        configuration.label
            .accessibilityElement(children: .combine)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: StyleMetrics.selectionWidth)
                    .modifier(DisabledLook())
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .tint)
                        .padding(Tokens.Spacing.xs)
                        .modifier(DisabledLook())
                        .accessibilityHidden(true)
                }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect(cornerRadius: cornerRadius))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension ButtonStyle where Self == TileButtonStyle {
    /// A picture tile, ringed and checked when selected.
    static func tile(selected: Bool, cornerRadius: Double = Tokens.Radius.m) -> TileButtonStyle {
        TileButtonStyle(isSelected: selected, cornerRadius: cornerRadius)
    }
}

/// A card that opens something (rule 50): put it on a `NavigationLink` or `Button` whose label is
/// the card's content. The label sits on the card's solid surface with the edge and size set by
/// `cardEdge(_:)` and `cardSize(_:)`; the label sets its own width and padding (the kit's card
/// kinds fill the width they're given). It shrinks a little while pressed, lifts under a pointer,
/// and gives a context menu's preview and a zoom transition the card's shape.
public struct TappableCardButtonStyle: ButtonStyle {
    private let cornerRadius: Double

    public init(cornerRadius: Double = Tokens.Radius.xl) {
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .cardBackground(cornerRadius: cornerRadius)
            .cardHoverEffect()
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .paced(.forge(duration: Tokens.Motion.Duration.quick), value: configuration.isPressed)
    }
}

private extension View {
    @ViewBuilder func cardHoverEffect() -> some View {
        #if os(iOS) || os(visionOS)
        hoverEffect(.lift)
        #else
        self
        #endif
    }
}

public extension ButtonStyle where Self == TappableCardButtonStyle {
    /// A card that opens something: `.buttonStyle(.card)` on a link or button.
    static var card: TappableCardButtonStyle { TappableCardButtonStyle() }
    /// A card that opens something, with a smaller corner, such as a tile in a grid.
    static func card(cornerRadius: Double) -> TappableCardButtonStyle { TappableCardButtonStyle(cornerRadius: cornerRadius) }
}

/// A row in a card that opens something, the way a list row behaves (rule 10): full width, at
/// least 44 points tall, highlighted with iOS's fill while pressed, dimmed while disabled, and
/// ending in the chevron of a page in the app or the arrow of a page in Safari. Its label is
/// usually a `LabeledContent`, which a `RowsCard` draws in `.cardRow`; in a `RowsCard` the row
/// runs to the card's edges and insets its label as the card insets its other rows.
public struct LinkRowButtonStyle: ButtonStyle {
    /// Where the row goes, which its trailing symbol says.
    public enum Destination: Sendable {
        /// A page in the app: a chevron.
        case page
        /// A page in Safari: an arrow out.
        case web
    }

    private let destination: Destination
    @Environment(\.cardRowInset) private var inset
    @Environment(\.cardRowPadding) private var padding
    @Environment(\.isEnabled) private var isEnabled

    public init(_ destination: Destination = .page) {
        self.destination = destination
    }

    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.s) {
            configuration.label
                .environment(\.cardRowInset, 0)
                .environment(\.cardRowPadding, 0)
                .environment(\.cardRowMinHeight, 0)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: destination == .web ? "arrow.up.right" : "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .opacity(isEnabled ? 1 : 0.45)
        .padding(.horizontal, inset ?? Tokens.Spacing.l)
        .padding(.vertical, padding)
        .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget, alignment: .leading)
        .contentShape(.rect)
        .background(configuration.isPressed ? AnyShapeStyle(.fill) : AnyShapeStyle(.clear))
    }
}

public extension ButtonStyle where Self == LinkRowButtonStyle {
    /// A row in a card that opens a page in the app: `.buttonStyle(.linkRow)`.
    static var linkRow: LinkRowButtonStyle { LinkRowButtonStyle() }
    /// A row in a card that opens `destination`: `.buttonStyle(.linkRow(.web))` for a page in Safari.
    static func linkRow(_ destination: LinkRowButtonStyle.Destination) -> LinkRowButtonStyle {
        LinkRowButtonStyle(destination)
    }
}

/// A color swatch for a curated set of colors (a printer's color, a filament's): the color in a
/// circle, ringed when selected, dimmed while pressed. The label isn't drawn; it names the color
/// for VoiceOver, which also hears whether it's selected.
public struct SwatchButtonStyle: ButtonStyle {
    private let color: Color
    private let isSelected: Bool
    private let side: Double

    public init(_ color: Color, isSelected: Bool, side: Double = Tokens.Size.hitTarget) {
        self.color = color
        self.isSelected = isSelected
        self.side = side
    }

    public func makeBody(configuration: Configuration) -> some View {
        Circle()
            .fill(color.gradient)
            .padding(Tokens.Spacing.xs)
            .overlay {
                if isSelected { Circle().strokeBorder(.secondary, lineWidth: StyleMetrics.selectionWidth) }
            }
            .frame(width: side, height: side)
            .modifier(DisabledLook())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.circle)
            .accessibilityRepresentation { configuration.label }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension ButtonStyle where Self == SwatchButtonStyle {
    /// A color swatch, ringed when selected: `.buttonStyle(.swatch(color, selected: true))`.
    static func swatch(_ color: Color, selected: Bool, side: Double = Tokens.Size.hitTarget) -> SwatchButtonStyle {
        SwatchButtonStyle(color, isSelected: selected, side: side)
    }
}

/// A symbol in a gray circle, filled with the thing's color once chosen, for a curated grid of
/// symbols (a printer's symbol, a list's). The label's icon is drawn; its title is what VoiceOver
/// and the Large Content Viewer say, and VoiceOver hears whether it's selected.
public struct GlyphButtonStyle: ButtonStyle {
    private let fill: Color
    private let isSelected: Bool
    private let side: Double

    public init(fill: Color, isSelected: Bool, side: Double = Tokens.Size.hitTarget) {
        self.fill = fill
        self.isSelected = isSelected
        self.side = side
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: side * 0.42, weight: .medium))
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .frame(width: side, height: side)
            .background(isSelected ? AnyShapeStyle(fill.gradient) : AnyShapeStyle(.fill.tertiary), in: .circle)
            .modifier(DisabledLook())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.circle)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension ButtonStyle where Self == GlyphButtonStyle {
    /// A symbol in a circle, filled with `fill` when selected: `.buttonStyle(.glyph(fill: color, selected: true))`.
    static func glyph(fill: Color, selected: Bool, side: Double = Tokens.Size.hitTarget) -> GlyphButtonStyle {
        GlyphButtonStyle(fill: fill, isSelected: selected, side: side)
    }
}

/// How a picture choice looks while it can't be chosen: gray and faded, as the kit's link rows
/// fade. A tile's own content dims through its card, so a tile takes this on its ring and check
/// only.
private struct DisabledLook: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .saturation(isEnabled ? 1 : 0)
            .opacity(isEnabled ? 1 : 0.45)
    }
}
