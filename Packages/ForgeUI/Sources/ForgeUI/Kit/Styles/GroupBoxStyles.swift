// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// iOS's `GroupBox` as a card that shows something (rule 50): the label above its content, on the
/// card's solid surface (rule 33) with the edge and size set by `cardEdge(_:)` and `cardSize(_:)`.
/// It runs the full width it's given and sets its container shape, so art inside clipped to
/// `ConcentricRectangle()` follows its corners. Being a group box, it stays one container for
/// VoiceOver and keeps its optional label. A card that opens something is a link or button with
/// `.buttonStyle(.card)` instead.
public struct CardGroupBoxStyle: GroupBoxStyle {
    private let spacing: Double
    private let padding: Double?
    private let cornerRadius: Double

    /// - Parameters:
    ///   - spacing: Between the label and the content.
    ///   - padding: Around both; 0 for rows that pad themselves; nil for the card size's own.
    ///   - cornerRadius: A smaller card's corner, such as a tile in a grid.
    public init(spacing: Double = Tokens.Spacing.m, padding: Double? = nil, cornerRadius: Double = Tokens.Radius.xl) {
        self.spacing = spacing
        self.padding = padding
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        CardGroupBox(configuration: configuration, spacing: spacing, padding: padding, cornerRadius: cornerRadius)
    }
}

private struct CardGroupBox: View {
    let configuration: GroupBoxStyleConfiguration
    let spacing: Double
    let padding: Double?
    let cornerRadius: Double
    @Environment(\.cardSize) private var size

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            configuration.label.font(.headline)
            configuration.content
        }
        .padding(padding ?? (size == .compact ? Tokens.Spacing.m : Tokens.Spacing.l))
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(cornerRadius: cornerRadius)
    }
}

public extension GroupBoxStyle where Self == CardGroupBoxStyle {
    /// A card that shows something: `.groupBoxStyle(.card)`.
    static var card: CardGroupBoxStyle { CardGroupBoxStyle() }
    /// The card with rows running to its edges, for content that pads itself.
    static var cardRows: CardGroupBoxStyle { CardGroupBoxStyle(padding: 0) }
    /// The card with its own spacing, padding and corner.
    static func card(spacing: Double = Tokens.Spacing.m, padding: Double? = nil,
                     cornerRadius: Double = Tokens.Radius.xl) -> CardGroupBoxStyle {
        CardGroupBoxStyle(spacing: spacing, padding: padding, cornerRadius: cornerRadius)
    }
}

public extension View {
    /// Puts this in a `GroupBox` drawn as a card (`CardGroupBoxStyle`). `padding` 0 for rows that
    /// pad themselves.
    func inCard(padding: Double? = nil, cornerRadius: Double = Tokens.Radius.xl) -> some View {
        GroupBox { self }.groupBoxStyle(.card(padding: padding, cornerRadius: cornerRadius))
    }
}
