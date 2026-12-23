// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// How the Workspace's three regions sit in a window of a given size (forge docs/ui-design.md,
/// "Layout classes"). Decided from the window's size, never the device.
enum WorkspaceArrangement: Equatable {
    /// Compact: the canvas full screen, the inspector in a bottom sheet (objects inside it).
    case sheet
    /// Compact height (a phone in landscape): the canvas, with the inspector as a side panel.
    case sidePanel
    /// Medium and wider: navigator, canvas, inspector. `navigatorShown` is the starting state
    /// of the collapsible navigator: hidden at medium, shown at expanded and large.
    case split(navigatorShown: Bool)

    init(size: CGSize) {
        if WorkspaceLayout.isCompactHeight(size.height) && size.width > size.height {
            self = .sidePanel
            return
        }
        switch WorkspaceLayout(width: size.width) {
        case .compact: self = .sheet
        case .medium: self = .split(navigatorShown: false)
        case .expanded, .large: self = .split(navigatorShown: true)
        }
    }
}
