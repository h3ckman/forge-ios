// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The kit's own components (ForgeUI), each with its Gallery entry (`docs/ui/gallery.md`). The
/// entries are declared in this folder, a file per kind of piece, and gathered here in
/// Browse's group order.
enum KitEntries {
    static let all: [GalleryEntry] = [
        // Navigation
        horizontalMenu, accessoryStatus, adaptations,
        // Lists & rows
        iconTile,
        // Collections & cards
        sectionHeader, shelf, flowLayout,
        // Status & data
        printerStateBadge, sliceSummary, codeBlock,
        // Forms & input
        actionButton, holdToConfirmButton, numberEntry, appearance,
        // Presentations
        whatsNewSheet,
        // Feedback & teaching
        filteredEmptyState, compactTip, motionPolicy, spotlight, printingPlaceholder,
        // Glass & overlays
        backdrop, glassControlGroup,
        // Shared styles (rule 49)
        capsuleLabel, ring, card, chipToggle, buttonStyles, hudToggle, stepsProgress, metricValues,
    ]
}
