// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The glass a `GlassCard` is drawn in.
public enum GlassCardStyle: String, CaseIterable, Identifiable, Sendable {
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

/// A card of Liquid Glass floating over imagery, such as a print's status over its camera or a
/// render. It's the deliberate exception to rule 33 (content is solid): use it only where the
/// picture behind *is* the page and the card is its control layer. With Reduce Transparency on
/// it's always solid, and with Increase Contrast it gets an edge (rule 45).
public struct GlassCard<Content: View>: View {
    private let style: GlassCardStyle
    private let tint: Color?
    private let content: Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    /// - Parameters:
    ///   - tint: The color for `.tinted`; the theme's tint when nil.
    public init(style: GlassCardStyle = .regular, tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.style = style
        self.tint = tint
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Tokens.Radius.xl)
        let padded = content
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerShape(shape)
        Group {
            if reduceTransparency || style == .solid {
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

    @Environment(\.tintColor) private var tintColor

    private var glass: Glass {
        switch style {
        case .regular, .solid: .regular
        case .clear: .clear
        case .tinted: .regular.tint((tint ?? tintColor).opacity(0.45))
        }
    }
}
