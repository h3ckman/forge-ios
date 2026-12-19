// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What the Gallery remembers between launches: pins, recent searches, Browse's view options,
/// and when it was last opened (for What's New).
@Observable @MainActor final class GalleryLibrary {
    enum Sort: String, CaseIterable, Identifiable {
        case group, name, recentlyChanged, mostUsed
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .group: "Group"
            case .name: "Name"
            case .recentlyChanged: "Recently Changed"
            case .mostUsed: "Most Used"
            }
        }
        var systemImage: String {
            switch self {
            case .group: "square.stack.3d.up"
            case .name: "textformat"
            case .recentlyChanged: "clock"
            case .mostUsed: "flame"
            }
        }
    }

    enum Arrangement: String, CaseIterable, Identifiable {
        case grid, list
        var id: String { rawValue }
        var name: LocalizedStringResource { self == .grid ? "Grid" : "List" }
        var systemImage: String { self == .grid ? "square.grid.2x2" : "list.bullet" }
    }

    /// Browse's horizontal menu.
    enum Shelf: String, CaseIterable, Identifiable {
        case all, native, components, patterns, scenes, drafts
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .all: "All"
            case .native: "Native"
            case .components: "Components"
            case .patterns: "Patterns"
            case .scenes: "Scenes"
            case .drafts: "Drafts"
            }
        }

        func contains(_ entry: GalleryEntry) -> Bool {
            switch self {
            case .all: true
            case .native: entry.layer == .native
            case .components: entry.layer == .component
            case .patterns: entry.layer == .pattern
            case .scenes: entry.layer == .scene
            case .drafts: entry.status == .draft
            }
        }
    }

    /// How the grid's cards show their entry: a picture framed one of three ways, or none.
    enum Thumbnails: String, CaseIterable, Identifiable {
        /// The part of the entry that matters (its control, or a part it marks with `cardFocus`),
        /// filling the picture at up to its actual size.
        case smartCrop
        /// The middle of the entry's picture, filling the card's picture.
        case fill
        /// The whole picture inside the card's, on the entry's backdrop.
        case fit
        /// Text cards, without pictures. Not `none`, which would read as an optional's nil.
        case off
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .smartCrop: "Smart Crop"
            case .fill: "Fill"
            case .fit: "Fit"
            case .off: "None"
            }
        }
        var systemImage: String {
            switch self {
            case .smartCrop: "viewfinder"
            case .fill: "arrow.up.left.and.arrow.down.right"
            case .fit: "arrow.down.right.and.arrow.up.left"
            case .off: "rectangle.slash"
            }
        }
    }

    /// The page Browse and See All sit on.
    enum Background: String, CaseIterable, Identifiable {
        /// The system background, as the App Store and Files use; cards take its secondary color.
        case plain
        /// The grouped background, as Settings uses.
        case grouped
        /// The grouped background with a wash of the app's tint fading in from the top.
        case tinted
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .plain: "Plain"
            case .grouped: "Grouped"
            case .tinted: "Tinted"
            }
        }
        var systemImage: String {
            switch self {
            case .plain: "rectangle"
            case .grouped: "rectangle.grid.1x2"
            case .tinted: "paintbrush"
            }
        }
    }

    var pinned: [String] { didSet { defaults.set(pinned, forKey: "pinned") } }
    var recentSearches: [String] { didSet { defaults.set(recentSearches, forKey: "recentSearches") } }
    var sort: Sort { didSet { defaults.set(sort.rawValue, forKey: "browse.sort") } }
    var arrangement: Arrangement { didSet { defaults.set(arrangement.rawValue, forKey: "browse.arrangement") } }
    var thumbnails: Thumbnails { didSet { defaults.set(thumbnails.rawValue, forKey: "browse.thumbnails") } }
    /// What sets a card apart from the page.
    var cardEdge: CardEdge { didSet { defaults.set(cardEdge.rawValue, forKey: "browse.cardEdge") } }
    var background: Background { didSet { defaults.set(background.rawValue, forKey: "browse.background") } }
    /// Cards' pictures run to their top and sides instead of sitting inset.
    var edgeToEdge: Bool { didSet { defaults.set(edgeToEdge, forKey: "browse.edgeToEdge") } }
    /// Cards per row in a compact-width window, and in a regular-width one; a window shows fewer
    /// when they wouldn't fit (`BrowseGrid`).
    var compactColumns: Int { didSet { defaults.set(compactColumns, forKey: "browse.columns.compact") } }
    var regularColumns: Int { didSet { defaults.set(regularColumns, forKey: "browse.columns.regular") } }
    var shelf: Shelf = .all
    var platforms: Set<Platform> = []
    var statuses: Set<Status> = []
    var hasOpenIssues = false
    var pinnedOnly = false
    /// When the Gallery was last opened, as an ISO date; nil on the first launch.
    let lastOpened: String?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pinned = defaults.stringArray(forKey: "pinned") ?? []
        recentSearches = defaults.stringArray(forKey: "recentSearches") ?? []
        sort = defaults.string(forKey: "browse.sort").flatMap(Sort.init(rawValue:)) ?? .group
        arrangement = defaults.string(forKey: "browse.arrangement").flatMap(Arrangement.init(rawValue:)) ?? .grid
        thumbnails = defaults.string(forKey: "browse.thumbnails").flatMap(Thumbnails.init(rawValue:)) ?? .smartCrop
        edgeToEdge = defaults.bool(forKey: "browse.edgeToEdge")
        cardEdge = defaults.string(forKey: "browse.cardEdge").flatMap(CardEdge.init(rawValue:)) ?? .none
        background = defaults.string(forKey: "browse.background").flatMap(Background.init(rawValue:)) ?? .grouped
        compactColumns = (defaults.object(forKey: "browse.columns.compact") as? Int)
            .map { BrowseGrid.clamp($0, to: BrowseGrid.compactRange) } ?? 2
        regularColumns = (defaults.object(forKey: "browse.columns.regular") as? Int)
            .map { BrowseGrid.clamp($0, to: BrowseGrid.regularRange) } ?? 4
        lastOpened = defaults.string(forKey: "lastOpened")
    }

    /// Records today as the last opening; What's New compares entries with the previous one.
    func markOpened() {
        defaults.set(Self.today, forKey: "lastOpened")
    }

    static var today: String { Date.now.formatted(.iso8601.year().month().day()) }

    func isPinned(_ id: String) -> Bool { pinned.contains(id) }

    func togglePin(_ id: String) {
        if let index = pinned.firstIndex(of: id) { pinned.remove(at: index) } else { pinned.append(id) }
    }

    func remember(search: String) {
        let trimmed = search.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        recentSearches.removeAll { $0 == trimmed }
        recentSearches.insert(trimmed, at: 0)
        recentSearches = Array(recentSearches.prefix(6))
    }

    // MARK: Filtering

    /// The filters that are on, besides the horizontal menu, in words.
    var activeFilters: [LocalizedStringResource] {
        var filters: [LocalizedStringResource] = []
        if shelf != .all { filters.append(shelf.name) }
        for platform in Platform.allCases where platforms.contains(platform) { filters.append(platform.name) }
        for status in Status.allCases where statuses.contains(status) { filters.append(status.name) }
        if hasOpenIssues { filters.append("Has open issues") }
        if pinnedOnly { filters.append("Pinned only") }
        return filters
    }

    var isFiltered: Bool { !activeFilters.isEmpty }

    func clearFilters() {
        shelf = .all
        platforms = []
        statuses = []
        hasOpenIssues = false
        pinnedOnly = false
    }

    /// The entries Browse shows: the shelf, the filters, then the sort.
    func visible(_ entries: [GalleryEntry]) -> [GalleryEntry] {
        let shown = entries.filter { entry in
            shelf.contains(entry)
                && (platforms.isEmpty || !platforms.isDisjoint(with: entry.platforms))
                && (statuses.isEmpty || statuses.contains(entry.status))
                && (!hasOpenIssues || !entry.openIssues.isEmpty)
                && (!pinnedOnly || isPinned(entry.id))
        }
        switch sort {
        case .group: return shown
        case .name: return shown.sorted { String(localized: $0.name).localizedStandardCompare(String(localized: $1.name)) == .orderedAscending }
        case .recentlyChanged: return shown.sorted { $0.changed > $1.changed }
        case .mostUsed: return shown.sorted { $0.usedIn.count > $1.usedIn.count }
        }
    }
}
