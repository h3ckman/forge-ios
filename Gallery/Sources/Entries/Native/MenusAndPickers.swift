// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
/// Each entry and its stage live in `Forms/` and `Menus/`.
enum MenusAndPickersEntries {
    static let all: [GalleryEntry] = [menus, menuStyles, sortFilterMenus, toolbarPickers, contextMenus, editMenu,
                                      pickers, pushedPickers, listPickers, pushedListPickers]
}
