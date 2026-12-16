// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Shelves and section headers, the collection browser, and cards (glass cards included) (Phase 0b).
/// The entries are declared in this folder, a file per family, and gathered here.
enum CollectionPatternEntries {
    static let all: [GalleryEntry] = [
        shelves, collectionBrowser, cards, cardSizes, cardStates, cardBehavior, glassCard,
    ]
}
