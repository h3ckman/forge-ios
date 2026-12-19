// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What the grid, the list and the columns need to draw and act on an item: the store, the
/// details read so far, the root's labels, the item opening, and how to act. One value, so
/// the three layouts take the same thing and hold no rules of their own.
struct LibraryItemContext {
    let store: ProjectsStore
    let details: [URL: ProjectDetails]
    let labels: LibraryLabels
    /// The item being opened (downloading or reading), for its spinner.
    let opening: URL?
    let perform: (LibraryItemAction, LibraryItem) -> Void

    func details(of item: LibraryItem) -> ProjectDetails? {
        item.project.flatMap { details[$0.url] }
    }

    func actions(for item: LibraryItem) -> LibraryItemActions {
        LibraryItemActions(item: item, details: details(of: item))
    }
}
