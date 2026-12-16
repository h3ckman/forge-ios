// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Personal touches and their art, profile and account, and Siri cards (Phase 0b).
enum IdentityPatternEntries {
    static let all: [GalleryEntry] = [
        // 20: personal touches
        identityEditor,
        identityPickers,
        identityInUse,
        identityHeroHeader,
        identityFromName,
        // 21: profile and account
        accountRow,
        accountPage,
        catalogSignIns,
        deleteAccount,
        // 18: Siri cards and the places around Siri
        siriPrintStatus,
        siriConfirmation,
        siriSearchResults,
        siriMakePart,
        siriSliceResult,
        siriSpools,
        siriCamera,
        siriWhyFailed,
        siriErrors,
        spotlightItems,
        appShortcuts,
    ]
}
