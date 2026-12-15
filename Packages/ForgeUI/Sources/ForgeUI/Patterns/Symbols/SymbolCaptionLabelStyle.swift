// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A label with its symbol above its title, centered: a tool picker, a grid of symbols, a
/// shelf of spools. It restyles SwiftUI's own `Label`, so the label keeps its accessibility (one
/// element, read by its title) and works inside buttons with any button style. The symbol takes
/// the surrounding font; the title is a caption unless it sets its own.
///
/// ```swift
/// Button { generate() } label: { Label("Generate", systemImage: "wand.and.stars") }
///     .labelStyle(.symbolCaption)
///     .buttonStyle(.glass)
/// ```
public struct SymbolCaptionLabelStyle: LabelStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            configuration.icon
                .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            configuration.title
                .font(.caption)
                .multilineTextAlignment(.center)
        }
    }
}

public extension LabelStyle where Self == SymbolCaptionLabelStyle {
    /// The symbol above its title, centered.
    static var symbolCaption: SymbolCaptionLabelStyle { SymbolCaptionLabelStyle() }
}

#Preview("Symbol and caption") {
    HStack(spacing: Tokens.Spacing.l) {
        Label("Nozzle", systemImage: "flame")
        Label { Text("Spool") } icon: { Image(ForgeSymbol.spool) }
        Button {} label: { Label("Generate", systemImage: "wand.and.stars") }
            .buttonStyle(.glass)
    }
    .font(.title)
    .labelStyle(.symbolCaption)
}
