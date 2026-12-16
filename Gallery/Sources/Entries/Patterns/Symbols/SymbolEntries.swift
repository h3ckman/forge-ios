// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The symbol language, our custom symbols and the Thingforge glyph (Phase 0b). The
/// Foundations › Symbols page shows them all together.
enum SymbolEntries {
    static let all: [GalleryEntry] = [symbolLanguage, customSymbols, thingforgeGlyph]
}
