// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The scenes: demo screens built only from kit pieces, with live sample data (Phase 0b). Each
/// half lives in its own folder.
enum SceneEntries {
    static let all: [GalleryEntry] = PrinterAndLibraryScenes.all + CreateAndSystemScenes.all
}
