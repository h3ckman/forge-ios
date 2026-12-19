// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation

/// Where Discover's home is: loading, the content with a note for each source that failed, or,
/// with nothing to show, offline, failed or empty. Pure, so it's tested without a screen.
enum DiscoverHomePhase: Equatable {
    /// A source whose home failed, shown where its shelf would be.
    struct Note: Identifiable, Equatable {
        var source: CatalogSourceID
        var name: String
        var kind: CatalogSource.Kind
        var error: CatalogError
        var id: CatalogSourceID { source }

        var explanation: String { error.explained(source: name) }
        var offersSignIn: Bool { error.offersSignIn }
    }

    case loading
    /// Nothing to show and every failure looks like a lost connection.
    case offline
    /// Nothing to show and a source refused: the first one's explanation.
    case failed(explanation: String)
    /// Nothing to show and nothing failed; Sign In when sites are offered.
    case empty(offersSignIn: Bool)
    /// The home, with the failed sources' notes in the sources' order.
    case content(notes: [Note])

    /// - Parameters:
    ///   - sources: The catalog's sources, in the home's order; notes follow it.
    ///   - offersSites: Whether this build can reach other sites, so the empty state offers Sign In.
    init(isLoaded: Bool, hasContent: Bool, failures: [CatalogSourceID: CatalogError], sources: [CatalogSource],
         offersSites: Bool) {
        guard isLoaded else { self = .loading; return }
        let notes = Self.notes(failures: failures, sources: sources)
        if hasContent {
            self = .content(notes: notes)
        } else if notes.isEmpty {
            self = .empty(offersSignIn: offersSites)
        } else if notes.allSatisfy(\.error.isConnection) {
            self = .offline
        } else {
            self = .failed(explanation: notes[0].explanation)
        }
    }

    /// One note per failure: the sources' order first, then any source the catalog no longer
    /// lists, by id.
    static func notes(failures: [CatalogSourceID: CatalogError], sources: [CatalogSource]) -> [Note] {
        var notes = sources.compactMap { source in
            failures[source.id].map { Note(source: source.id, name: source.name, kind: source.kind, error: $0) }
        }
        let listed = Set(sources.map(\.id))
        notes += failures.filter { !listed.contains($0.key) }
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map { Note(source: $0.key, name: $0.key.rawValue, kind: .site, error: $0.value) }
        return notes
    }

    /// Whether the home has anything to show: a hero, a shelf, Saved or Continue.
    static func hasContent(_ shelves: DiscoverHomeContent, saved: Int, recent: Int) -> Bool {
        !shelves.heroes.isEmpty || shelves.featured != nil || shelves.originals != nil || !shelves.sites.isEmpty
            || !shelves.more.isEmpty || saved > 0 || recent > 0
    }
}

extension DiscoverHomePhase {
    /// The phase of the model's home.
    @MainActor init(model: DiscoverModel) {
        let isLoaded = if case .loaded = model.home { true } else { false }
        self.init(isLoaded: isLoaded,
                  hasContent: Self.hasContent(model.shelves, saved: model.savedItems.count, recent: model.recentProjects.count),
                  failures: model.failures,
                  sources: model.catalog.sources,
                  offersSites: !model.offeredSites.isEmpty)
    }

    /// The notes the content shows, none in the other phases.
    var notes: [Note] {
        if case .content(let notes) = self { notes } else { [] }
    }
}
