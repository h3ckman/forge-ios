// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// iOS's `GroupBox` as a solid card on a grouped page: the grouped surface, the kit's corner and
/// padding, the label above its content (rule 49). Content cards are solid; glass is only for
/// controls (rule 33). Being a group box, it stays one container for VoiceOver and keeps its
/// optional label. iOS's own group box fill matches a grouped page's background, so it would
/// vanish there; this one is raised like a list's sections.
public struct SurfaceGroupBoxStyle: GroupBoxStyle {
    private let spacing: Double
    private let padding: Double

    /// - Parameters:
    ///   - spacing: Between the label and the content.
    ///   - padding: Around both; 0 for rows that pad themselves.
    public init(spacing: Double = Tokens.Spacing.m, padding: Double = Tokens.Spacing.l) {
        self.spacing = spacing
        self.padding = padding
    }

    public func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            configuration.label.font(.headline)
            configuration.content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

public extension GroupBoxStyle where Self == SurfaceGroupBoxStyle {
    /// A solid card on a grouped page: `.groupBoxStyle(.surface)`.
    static var surface: SurfaceGroupBoxStyle { SurfaceGroupBoxStyle() }
    /// The card with rows running to its edges, for content that pads itself.
    static var surfaceRows: SurfaceGroupBoxStyle { SurfaceGroupBoxStyle(padding: 0) }
    /// The card with its own spacing and padding.
    static func surface(spacing: Double = Tokens.Spacing.m, padding: Double = Tokens.Spacing.l) -> SurfaceGroupBoxStyle {
        SurfaceGroupBoxStyle(spacing: spacing, padding: padding)
    }
}

public extension View {
    /// Puts this in a `GroupBox` drawn as a solid card (`SurfaceGroupBoxStyle`). `padding` 0 for
    /// rows that pad themselves.
    func inSurface(padding: Double = Tokens.Spacing.l) -> some View {
        GroupBox { self }.groupBoxStyle(.surface(padding: padding))
    }
}
