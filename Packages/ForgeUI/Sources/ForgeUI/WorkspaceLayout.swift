// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The layout class for a window, from its width (and height), on Android's
/// window size class breakpoints so every Forge app shares them (forge docs/ui-design.md).
/// The numbers come from the layout tokens (forge `design/tokens/layout.tokens.json`).
/// Lay out by this, never by device type: iPad windows resize freely.
public enum WorkspaceLayout: String, Sendable, CaseIterable {
    case compact, medium, expanded, large

    public static let mediumMinWidth = CGFloat(Tokens.Layout.Width.medium)
    public static let expandedMinWidth = CGFloat(Tokens.Layout.Width.expanded)
    public static let largeMinWidth = CGFloat(Tokens.Layout.Width.large)
    /// Below this height (a phone in landscape) the canvas comes first and panels go to the side.
    public static let compactHeight = CGFloat(Tokens.Layout.Height.compact)

    public init(width: CGFloat) {
        switch width {
        case ..<Self.mediumMinWidth: self = .compact
        case ..<Self.expandedMinWidth: self = .medium
        case ..<Self.largeMinWidth: self = .expanded
        default: self = .large
        }
    }

    public static func isCompactHeight(_ height: CGFloat) -> Bool { height < compactHeight }
}

private struct WorkspaceLayoutKey: EnvironmentKey {
    static let defaultValue: WorkspaceLayout = .compact
}

public extension EnvironmentValues {
    /// The current window's layout class, set by `.measuresWorkspaceLayout()` at the root.
    var workspaceLayout: WorkspaceLayout {
        get { self[WorkspaceLayoutKey.self] }
        set { self[WorkspaceLayoutKey.self] = newValue }
    }
}

public extension View {
    /// Measures the container and publishes its layout class to the environment.
    func measuresWorkspaceLayout() -> some View { modifier(MeasuresWorkspaceLayout()) }
}

private struct MeasuresWorkspaceLayout: ViewModifier {
    @State private var layout: WorkspaceLayout = .compact
    func body(content: Content) -> some View {
        content
            .environment(\.workspaceLayout, layout)
            .onGeometryChange(for: WorkspaceLayout.self) { WorkspaceLayout(width: $0.size.width) } action: { layout = $0 }
    }
}
