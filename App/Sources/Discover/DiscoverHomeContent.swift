// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation

/// What Discover's home shows, in order (forge D-33 update, round 3 Flow 10): heroes that mix
/// sources, then short shelves (Featured mixed across sources, Thingforge Originals, one per
/// signed-in site, Thingforge's curated lists such as NASA's lower down). Built from the
/// catalogue's combined home so it's testable without a screen.
struct DiscoverHomeContent: Equatable {
    /// One row of cards with its See All.
    struct Shelf: Identifiable, Equatable {
        var id: String
        var title: String
        var subtitle: String?
        var items: [CatalogItem]
        var seeAll: CatalogRoute?
    }

    var heroes: [CatalogStory] = []
    var featured: Shelf?
    var originals: Shelf?
    /// One per signed-in site, in the order the person turned them on.
    var sites: [Shelf] = []
    /// Thingforge's own lists (Space, from NASA; kits) and anything else a source offers.
    var more: [Shelf] = []

    /// About six on a shelf: enough to fill an iPad row, short enough to reach the next shelf.
    static let shelfLength = 6
    static let heroCount = 6

    init() {}

    init(home: CatalogHome, sources: [CatalogSource]) {
        let kinds = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sites = sources.filter { $0.kind == .site }
        let sections = { (source: CatalogSourceID) in home.sections.filter { $0.source == source } }
        /// A site's own pick: the section that runs its featured collection.
        func picks(_ site: CatalogSourceID) -> CatalogSection? {
            sections(site).first { $0.seeAll?.collection == "featured" } ?? sections(site).first
        }

        // Heroes: the first site, Thingforge's stories, the other sites, an Original; one from each in turn.
        let curatedStories = home.stories.filter { kinds[$0.item.source]?.kind != .site }
        let siteStories = sites.map { site in
            (picks(site.id)?.items ?? []).filter { !$0.images.isEmpty }.prefix(2).map { Self.story(for: $0, from: site) }
        }
        let originalStory = sections(.originals).first?.items.first.map(Self.originalsStory)
        var groups: [[CatalogStory]] = []
        if let first = siteStories.first { groups.append(first) }
        groups.append(curatedStories)
        groups += siteStories.dropFirst()
        if let originalStory { groups.append([originalStory]) }
        heroes = Array(Self.interleave(groups).prefix(Self.heroCount))

        // Featured, mixed: Thingforge's picks and each site's, one from each in turn.
        let curatedItems = Self.unique(home.stories.map(\.item) + sections(.featured).flatMap(\.items))
        let mixed = Self.unique(Self.interleave([curatedItems] + sites.map { picks($0.id)?.items ?? [] }))
        if !mixed.isEmpty {
            let title = String(localized: "Featured")
            featured = Shelf(id: "featured", title: title, items: Array(mixed.prefix(Self.shelfLength)),
                             seeAll: mixed.count > Self.shelfLength ? .shelf(title: title, items: mixed) : nil)
        }

        if let section = sections(.originals).first {
            originals = Self.shelf(section, title: String(localized: "Thingforge Originals"),
                                   subtitle: String(localized: "Our own models, made to print well"))
        }

        // Each signed-in site's other shelf: what's new or popular there; its picks already joined Featured.
        self.sites = sites.compactMap { site in
            let own = sections(site.id)
            let shelf = own.first { $0.id != picks(site.id)?.id } ?? own.first
            return shelf.map { Self.shelf($0) }
        }

        let placed: Set<CatalogSourceID> = Set(sites.map(\.id)).union([.originals, .saved, .recent])
        more = home.sections.filter { !placed.contains($0.source) }.map { Self.shelf($0) }
    }

    // MARK: Building blocks

    static func shelf(_ section: CatalogSection, title: String? = nil, subtitle: String? = nil) -> Shelf {
        let title = title ?? section.title
        return Shelf(id: section.id, title: title, subtitle: subtitle ?? section.subtitle,
                     items: Array(section.items.prefix(shelfLength)),
                     seeAll: section.seeAll.map { .list(title: title, source: section.source, query: $0) }
                       ?? (section.items.count > shelfLength ? .shelf(title: title, items: section.items) : nil))
    }

    /// A site's model as a hero: the site as the kicker, the model's name, who made it.
    static func story(for item: CatalogItem, from site: CatalogSource) -> CatalogStory {
        CatalogStory(id: "site.\(item.id.source.rawValue).\(item.id.key)",
                     kicker: String(localized: "From \(site.name)"),
                     title: item.title,
                     body: item.creator.map { String(localized: "By \($0.name), on \(site.name).") } ?? site.name,
                     item: item)
    }

    /// One of Thingforge's own models as a hero, in its own words.
    static func originalsStory(_ item: CatalogItem) -> CatalogStory {
        CatalogStory(id: "originals.hero", kicker: String(localized: "Thingforge Originals"),
                     title: item.title,
                     body: item.summary ?? String(localized: "Our own models, made to print well."),
                     item: item)
    }

    /// One from each list in turn, until all run out.
    static func interleave<T>(_ lists: [[T]]) -> [T] {
        var result: [T] = []
        var index = 0
        while true {
            let round = lists.compactMap { $0.indices.contains(index) ? $0[index] : nil }
            if round.isEmpty { return result }
            result += round
            index += 1
        }
    }

    static func unique(_ items: [CatalogItem]) -> [CatalogItem] {
        var seen: Set<CatalogItem.ID> = []
        return items.filter { seen.insert($0.id).inserted }
    }
}
