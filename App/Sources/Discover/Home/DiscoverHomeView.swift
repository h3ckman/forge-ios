// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI
import TipKit

/// Discover's home (forge D-33; `scene.discover`): stories paging one at a time, then shelves
/// with See All: Featured across sources, Thingforge Originals, Continue into Library, each
/// signed-in site, Thingforge's other lists, Saved; then Browse by Category, From Other Sites
/// and the Featured list's date. A source that failed keeps its place as a note. Every card
/// zooms into its page. Works with no printer, no sites and no projects (D-36).
struct DiscoverHomeView: View {
    let model: DiscoverModel
    let sites: DiscoverSites
    let sourcesRequest: DiscoverSourcesRequest
    let projects: ProjectsStore
    @Namespace private var zoom
    @Environment(AppRouter.self) private var router
    @Environment(\.openHelp) private var openHelp
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.dynamicTypeSize) private var typeSize
    private let signInTip = DiscoverSignInTip()
    private let tourTip = TourStartTip()
    /// Whether each tip is drawn: TipKit decides, and a hidden `TipView` has no height. The
    /// space under a tip follows it, outside its card, so a closed tip leaves no gap.
    @State private var showsTour = false
    @State private var showsSignIn = false
    /// The scroll view's visible height, so a message with nothing above it sits centered and
    /// can still be pulled down to load again.
    @State private var viewport: CGFloat = 0

    var body: some View {
        let phase = DiscoverHomePhase(model: model)
        let columns = DiscoverColumns(layout: layout, typeSize: typeSize)
        ScrollView {
            ContentStateView(contentPhase(phase), placement: .centered) {
                home(notes: phase.notes, columns: columns)
            } placeholder: {
                placeholder(columns)
            }
            .frame(minHeight: showsMessage(phase) ? viewport : nil)
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
        } action: { _, height in
            viewport = max(0, height)
        }
        .refreshable { await model.load() }
        .background(Backdrop.groupedBackground)
        .rebuiltCatalogDestinations(model: model, zoom: zoom, projects: projects, sites: sites, sourcesRequest: sourcesRequest)
        .rebuiltDiscoverSourcesSheet(active: router.tab == .discover, request: sourcesRequest, sites: sites)
        .task { await model.load() }
        .onReceive(NotificationCenter.default.publisher(for: SharedImports.didFile)) { _ in
            Task { await model.refreshPersonal() }
        }
    }

    // MARK: The phases

    private func showsMessage(_ phase: DiscoverHomePhase) -> Bool {
        switch phase {
        case .offline, .failed, .empty: true
        case .loading, .content: false
        }
    }

    private func contentPhase(_ phase: DiscoverHomePhase) -> ContentPhase {
        let tryAgain = ContentMessage.Action(Text("Try Again", tableName: "Discover", comment: "Discover failed to load: loads it again"),
                                             systemImage: "arrow.clockwise") { Task { await model.load() } }
        switch phase {
        case .loading:
            return .loading(.redacted)
        case .content:
            return .content
        case .offline:
            return .offline(ContentMessage(Text("You're Offline", tableName: "Discover", comment: "Discover offline: title"),
                                           systemImage: "wifi.slash",
                                           description: Text("Discover needs the internet. Library and your printers on this network still work.",
                                                             tableName: "Discover", comment: "Discover offline: what still works"),
                                           action: tryAgain))
        case .failed(let explanation):
            return .failed(ContentMessage(Text("Couldn't Load Discover", tableName: "Discover", comment: "Discover failed: title"),
                                          systemImage: "exclamationmark.icloud", description: Text(verbatim: explanation), action: tryAgain),
                           details: nil)
        case .empty(let offersSignIn):
            let signIn = ContentMessage.Action(Text("Sign In to a Site", tableName: "Discover", comment: "Discover empty: opens the sources"),
                                               systemImage: "person.crop.circle.badge.plus") { sourcesRequest.open() }
            return .empty(ContentMessage(Text("Nothing to Discover Yet", tableName: "Discover", comment: "Discover empty: title"),
                                         systemImage: "safari",
                                         description: Text("Sign in to a site to see its models here, or pull down to try again.",
                                                           tableName: "Discover", comment: "Discover empty: what to do"),
                                         action: offersSignIn ? signIn : nil))
        }
    }

    // MARK: The home

    private func home(notes: [DiscoverHomePhase.Note], columns: DiscoverColumns) -> some View {
        let shelves = model.shelves
        let siteSources = model.catalog.sources.filter { $0.kind == .site }
        let placed: Set<CatalogSourceID> = Set(siteSources.map(\.id)).union([.featured, .originals])
        return LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
            VStack(alignment: .leading, spacing: 0) {
                tips(columns)
                if !shelves.heroes.isEmpty { heroes(shelves.heroes, columns: columns) }
            }
            if let note = notes.first(where: { $0.source == .featured }) {
                noteView(note, columns: columns)
            } else if let featured = shelves.featured {
                shelf(featured, columns: columns)
            }
            if let note = notes.first(where: { $0.source == .originals }) {
                noteView(note, columns: columns)
            } else if let originals = shelves.originals {
                shelf(originals, columns: columns)
            }
            continueShelf(columns)
            ForEach(siteSources) { site in
                if let note = notes.first(where: { $0.source == site.id }) {
                    noteView(note, columns: columns)
                } else if let siteShelf = shelves.sites.first(where: { $0.items.first?.id.source == site.id }) {
                    shelf(siteShelf, columns: columns)
                }
            }
            ForEach(notes.filter { !placed.contains($0.source) }) { noteView($0, columns: columns) }
            ForEach(shelves.more) { shelf($0, columns: columns) }
            savedShelf(columns)
            browseByCategory(columns)
            fromOtherSites.padding(.horizontal, columns.margin)
            footer.padding(.horizontal, columns.margin)
        }
        .padding(.vertical, Tokens.Spacing.l)
    }

    /// The tips scroll with the page, inline at its top.
    @ViewBuilder private func tips(_ columns: DiscoverColumns) -> some View {
        TipView(TipsSetting.tour.currentTip as? TourStartTip) { _ in
            tourTip.invalidate(reason: .actionPerformed)
            openHelp(.gettingStarted)
        }
        .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { showsTour = $0 }
        .padding(.horizontal, columns.margin)
        .padding(.bottom, showsTour ? Tokens.Spacing.xl : 0)
        if model.invitesSignIn {
            TipView(signInTip) { _ in
                signInTip.invalidate(reason: .actionPerformed)
                sourcesRequest.open()
            }
            .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { showsSignIn = $0 }
            .padding(.horizontal, columns.margin)
            .padding(.bottom, showsSignIn ? Tokens.Spacing.xl : 0)
        }
    }

    private func heroes(_ stories: [CatalogStory], columns: DiscoverColumns) -> some View {
        Shelf(stories, columns: columns.heroes, peeks: true, paging: .byOne) { story in
            CardLink(value: CatalogRoute.item(story.item), zoomIn: zoom) {
                DiscoverHeroCardView(story: story, model: model)
            }
            .cardSize(.fullBleed)
            .accessibilityIdentifier("discover.hero.\(story.id)")
        }
        .contentMargins(.horizontal, columns.margin, for: .scrollContent)
    }

    private func shelf(_ shelf: DiscoverHomeContent.Shelf, columns: DiscoverColumns) -> some View {
        CatalogShelfSectionView(title: Text(verbatim: shelf.title), subtitle: shelf.subtitle.map { Text(verbatim: $0) }, seeAll: shelf.seeAll,
                                data: shelf.items.map(CatalogBrowserEntry.init), columns: columns.models, margin: columns.margin) { entry in
            card(entry)
        }
    }

    private func card(_ entry: CatalogBrowserEntry) -> some View {
        CardLink(value: entry.id, zoomIn: zoom) {
            CatalogModelCardView(item: entry.item, model: model)
        }
        .contextMenu {
            CatalogCardMenuView(item: entry.item, model: model, sites: sites)
        } preview: {
            CatalogModelCardView(item: entry.item, model: model).frame(width: CardSize.large.minimumWidth * 1.4)
        }
    }

    private func noteView(_ note: DiscoverHomePhase.Note, columns: DiscoverColumns) -> some View {
        DiscoverSourceNoteView(note: note, retry: { await model.load() }, signIn: { sourcesRequest.open() })
            .padding(.horizontal, columns.margin)
    }

    /// The person's latest projects; each opens in Library.
    @ViewBuilder private func continueShelf(_ columns: DiscoverColumns) -> some View {
        if !model.recentProjects.isEmpty {
            CatalogShelfSectionView(title: Text("Continue", tableName: "Discover", comment: "Discover: the shelf of recent projects"),
                                    seeAllAction: { router.showLibrary(.all) }, data: model.recentProjects, columns: columns.models,
                                    margin: columns.margin) { item in
                Button {
                    if let url = item.pageURL { router.show(project: url) } else { router.showLibrary(.all) }
                } label: {
                    CatalogModelCardView(item: item, model: model)
                }
                .buttonStyle(.card)
            }
        }
    }

    @ViewBuilder private func savedShelf(_ columns: DiscoverColumns) -> some View {
        if !model.savedItems.isEmpty {
            let title = String(localized: "Saved", table: "Discover", comment: "Discover: the shelf of saved models")
            CatalogShelfSectionView(title: Text(verbatim: title),
                                    seeAll: .list(title: title, source: .saved, query: CatalogQuery()),
                                    data: model.savedItems.prefix(DiscoverHomeContent.shelfLength).map(CatalogBrowserEntry.init),
                                    columns: columns.models, margin: columns.margin) { entry in
                card(entry)
            }
        }
    }

    // MARK: Categories and the rest

    @ViewBuilder private func browseByCategory(_ columns: DiscoverColumns) -> some View {
        if !model.categories.isEmpty {
            CatalogShelfSectionView(title: Text("Browse by Category", tableName: "Discover", comment: "Discover: the categories' section"),
                                    data: model.categories, columns: columns.categories, rows: 2, margin: columns.margin) { entry in
                NavigationLink(value: CatalogRoute.category(entry.category)) {
                    CategoryTileView(category: entry.id, title: Text(verbatim: entry.category.title))
                }
                .buttonStyle(.card)
                .zoomSource(id: CatalogRoute.category(entry.category), in: zoom)
                .accessibilityIdentifier("discover.category.\(entry.id)")
            }
        }
    }

    private var fromOtherSites: some View {
        GroupBox {
            Text("Found a model on Printables, MakerWorld or another site? Share its page from Safari to Thingforge: it lands in your Library with its source, creator and license.",
                 tableName: "Discover", comment: "Discover: how to bring in a model from another site")
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label {
                Text("From Other Sites", tableName: "Discover", comment: "Discover: the card about sharing from other sites")
            } icon: {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .groupBoxStyle(.card())
    }

    @ViewBuilder private var footer: some View {
        if let updated = model.featuredUpdated {
            Text("Featured list updated \(updated.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt))). Pictures and downloads come straight from each model's source.",
                 tableName: "Discover", comment: "Discover's footer: the Featured list's date")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Loading

    /// Three shelves laid out with sample cards, redacted while the home loads (UI-47).
    private func placeholder(_ columns: DiscoverColumns) -> some View {
        LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
            ForEach(0..<3, id: \.self) { _ in
                CatalogShelfSectionView(title: Text(verbatim: "Featured models"), data: CatalogBrowserEntry.placeholders,
                                        columns: columns.models, margin: columns.margin) { entry in
                    CatalogModelCardView(item: entry.item, model: model).inCard(padding: 0)
                }
            }
        }
        .padding(.vertical, Tokens.Spacing.l)
    }
}
