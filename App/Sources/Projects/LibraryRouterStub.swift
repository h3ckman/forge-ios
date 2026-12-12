// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import ProjectStore

// Stands in for session B1's router fields (docs/plans/navigation-build.md, "Interfaces
// between sessions") until they land in `AppRouter`. Delete this file then.

/// What the iPad sidebar asks Library to show.
enum LibraryFilter: Hashable, Sendable {
    case all, models, prints, captures
    case folder(LibraryFolder.ID)
}

@MainActor @Observable
private final class LibraryRouterFields {
    static let shared = LibraryRouterFields()
    var searchQuery: String?
    var libraryFilter: LibraryFilter?
}

extension AppRouter {
    /// Switches to Search with the query filled in.
    var searchQuery: String? {
        get { LibraryRouterFields.shared.searchQuery }
        set {
            LibraryRouterFields.shared.searchQuery = newValue
            if newValue != nil { tab = .search }
        }
    }

    var libraryFilter: LibraryFilter? {
        get { LibraryRouterFields.shared.libraryFilter }
        set { LibraryRouterFields.shared.libraryFilter = newValue }
    }
}
