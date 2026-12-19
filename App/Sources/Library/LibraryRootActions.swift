// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// What the tab root's toolbar and empty state do: + and its items, and Settings.
struct LibraryRootActions {
    let newPlate: () -> Void
    let importModel: () -> Void
    let addFolder: () -> Void
    let findModel: () -> Void
    /// Settings; nil where there's no Settings button (tests).
    let settings: (() -> Void)?
}
