// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
/// Each entry and its stage live in `Forms/`.
enum FormsAndInputEntries {
    static let all: [GalleryEntry] = [
        textFields, toggles, sliders, steppers, datePickers, colorPicker, photoFilePickers,
    ]
}
