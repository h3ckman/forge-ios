// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// How many cards Discover's shelves show across: density from `WorkspaceLayout`, and one card
/// across at the accessibility sizes, so titles have the width to wrap rather than cut (UI-44).
struct DiscoverColumns {
    let layout: WorkspaceLayout
    let typeSize: DynamicTypeSize

    var heroes: Int {
        guard !typeSize.isAccessibilitySize else { return 1 }
        return switch layout {
        case .compact: 1
        case .medium, .expanded: 2
        case .large: 3
        }
    }

    var models: Int {
        guard !typeSize.isAccessibilitySize else { return 1 }
        return switch layout {
        case .compact: 2
        case .medium: 3
        case .expanded: 4
        case .large: 6
        }
    }

    var categories: Int {
        guard !typeSize.isAccessibilitySize else { return 1 }
        return layout == .compact ? 2 : 4
    }

    /// The page's side margin, which shelf headers keep and the cards start from.
    var margin: CGFloat { layout == .compact ? Tokens.Spacing.l : Tokens.Spacing.xl }
}
