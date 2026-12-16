// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A full-color icon tile: a white symbol on a colored square, for things with an identity
/// (settings sections, printers, materials, sources; `docs/conventions/ui.md` rule 36). Its size
/// follows Dynamic Type, and its corners are concentric with the tile.
public struct IconTile: View {
    public enum Size: Sendable { case small, regular, large }

    private let image: Image
    private let color: Color
    @ScaledMetric private var side: Double

    public init(systemImage: String, color: Color, size: Size = .regular) {
        self.init(image: Image(systemName: systemImage), color: color, size: size)
    }

    /// A tile for a symbol that isn't an SF Symbol by name, such as one of ours
    /// (`Image(ForgeSymbol.spool)`).
    public init(image: Image, color: Color, size: Size = .regular) {
        self.image = image
        self.color = color
        switch size {
        case .small: _side = ScaledMetric(wrappedValue: 28, relativeTo: .body)
        case .regular: _side = ScaledMetric(wrappedValue: 36, relativeTo: .body)
        case .large: _side = ScaledMetric(wrappedValue: 56, relativeTo: .title)
        }
    }

    public var body: some View {
        image
            .font(.system(size: side * 0.5, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.white)
            .frame(width: side, height: side)
            .background(color.gradient, in: .rect(cornerRadius: side * 0.26))
            .accessibilityHidden(true)
    }
}

#Preview("Icon tiles") {
    HStack {
        IconTile(systemImage: "printer.fill", color: .blue, size: .small)
        IconTile(systemImage: "cube.fill", color: .orange)
        IconTile(systemImage: "sparkles", color: .purple, size: .large)
    }
}
