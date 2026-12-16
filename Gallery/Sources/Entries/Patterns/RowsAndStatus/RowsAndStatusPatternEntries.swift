// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Rich rows, the status hero, metric chips and stat tiles, the settings form, empty, loading and error states, and live-value motion (Phase 0b).
enum RowsAndStatusPatternEntries {
    static let all: [GalleryEntry] = [
        richRows,
        statusHero,
        metricChips,
        settingsForm,
        contentStates,
        liveValues,
        stateChanges,
    ]
}
