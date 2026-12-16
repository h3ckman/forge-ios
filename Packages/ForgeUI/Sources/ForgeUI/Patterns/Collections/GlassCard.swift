// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The glass a glass card is drawn in (`GlassGroupBoxStyle`).
public enum GlassCardKind: String, CaseIterable, Identifiable, Sendable {
    /// The system's regular glass: frosted, legible over anything.
    case regular
    /// Clear glass: the picture shows through; only over calm, dark-enough imagery.
    case clear
    /// Regular glass tinted with a color that means something (a state, a filament).
    case tinted
    /// No glass: the solid card it becomes with Reduce Transparency on.
    case solid

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .regular: "Regular"
        case .clear: "Clear"
        case .tinted: "Tinted"
        case .solid: "Solid"
        }
    }
}

/// iOS's `GroupBox` as a card of Liquid Glass floating over imagery, such as a print's status over
/// its camera or a render. It's the deliberate exception to rule 33 (content is solid): use it only
/// where the picture behind *is* the page and the card is its control layer. Its optional label
/// sits above the content. With Reduce Transparency on it's always solid, and with Increase
/// Contrast it gets an edge (rule 45).
public struct GlassGroupBoxStyle: GroupBoxStyle {
    private let kind: GlassCardKind
    private let tint: Color?

    /// - Parameters:
    ///   - tint: The color for `.tinted`; the theme's tint when nil.
    public init(_ kind: GlassCardKind = .regular, tint: Color? = nil) {
        self.kind = kind
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        GlassGroupBox(configuration: configuration, kind: kind, tint: tint)
    }
}

public extension GroupBoxStyle where Self == GlassGroupBoxStyle {
    /// A card of regular glass over imagery: `.groupBoxStyle(.glass)`.
    static var glass: GlassGroupBoxStyle { GlassGroupBoxStyle() }

    /// A card of glass over imagery: `.groupBoxStyle(.glass(.clear))`, or `.glass(.tinted, tint: color)`.
    static func glass(_ kind: GlassCardKind, tint: Color? = nil) -> GlassGroupBoxStyle {
        GlassGroupBoxStyle(kind, tint: tint)
    }
}

private struct GlassGroupBox: View {
    let configuration: GroupBoxStyleConfiguration
    let kind: GlassCardKind
    let tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Tokens.Radius.xl)
        let padded = VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            configuration.label.font(.headline)
            configuration.content
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerShape(shape)
        Group {
            if reduceTransparency || kind == .solid {
                padded.background(Backdrop.groupedSurface, in: shape)
            } else {
                padded.glassEffect(glass, in: shape)
            }
        }
        .overlay {
            if contrast == .increased {
                shape.strokeBorder(.primary.opacity(0.35), lineWidth: 1).accessibilityHidden(true)
            }
        }
    }

    private var glass: Glass {
        switch kind {
        case .regular, .solid: .regular
        case .clear: .clear
        case .tinted: .regular.tint((tint ?? tintColor).opacity(0.45))
        }
    }
}
