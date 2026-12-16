// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// iOS's `GroupBox` as a card of Liquid Glass floating over imagery, such as a print's status over
/// its camera or a render. It's the deliberate exception to rule 33 (content is solid): use it only
/// where the picture behind *is* the page and the card is its control layer. Its optional label
/// sits above the content. It takes Apple's `Glass` value, so `.regular`, `.clear` and
/// `.tint(_:)` all work, and iOS's glass adapts to Reduce Transparency and Increase Contrast
/// itself.
public struct GlassGroupBoxStyle: GroupBoxStyle {
    private let glass: Glass
    private let isSolid: Bool

    public init(_ glass: Glass = .regular) {
        self.init(glass: glass, isSolid: false)
    }

    private init(glass: Glass, isSolid: Bool) {
        self.glass = glass
        self.isSolid = isSolid
    }

    /// The same card drawn solid, without glass: for comparing with the glass.
    public static let solid = GlassGroupBoxStyle(glass: .identity, isSolid: true)

    public func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Tokens.Radius.xl)
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            configuration.label.font(.headline)
            configuration.content
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerShape(shape)
        .background(isSolid ? AnyShapeStyle(Backdrop.groupedSurface) : AnyShapeStyle(.clear), in: shape)
        .glassEffect(glass, in: shape)
    }
}

public extension GroupBoxStyle where Self == GlassGroupBoxStyle {
    /// A card of regular glass over imagery: `.groupBoxStyle(.glass)`.
    static var glass: GlassGroupBoxStyle { GlassGroupBoxStyle() }

    /// A card of the given glass over imagery: `.groupBoxStyle(.glass(.clear))`, or
    /// `.glass(.regular.tint(color.opacity(0.45)))` for a tint that means something.
    static func glass(_ glass: Glass) -> GlassGroupBoxStyle {
        GlassGroupBoxStyle(glass)
    }
}
