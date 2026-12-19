// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
/// Each is declared beside its stage in `Presentations/`. Every one presents itself on the stage
/// and in snapshots (`presentsOnAppear`), never on cards, and keeps a button that presents again.
enum PresentationsEntries {
    static let all: [GalleryEntry] = [
        sheets, formSheets, tipSheets, fullScreenCover, inspector, popover, alerts, confirmationDialogs, shareSheet,
    ]
}
