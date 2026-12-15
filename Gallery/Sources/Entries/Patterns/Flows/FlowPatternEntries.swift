// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What's New and welcome sheets, the horizontal menu, nested presentations and menus, the task sheet, tips, guides, and the presentation motion patterns (Phase 0b).
/// Each is declared beside its stage in this folder; the horizontal menu's own entry is the kit
/// component's, in `Kit/KitNavigation.swift`.
enum FlowPatternEntries {
    static let all: [GalleryEntry] = [
        nestedMenus, welcomeAndWhatsNew, taskSheet, nestedPresentations,
        chipSelection, tileToPage, buttonToSheet, tips, guides,
    ]
}
