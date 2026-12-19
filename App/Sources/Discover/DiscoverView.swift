// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI
import TipKit

/// Discover's home (forge D-33 update, `docs/features/discover.md`; round 3, Flow 10): heroes that mix
/// sources, then short shelves with See All (Featured across sources, Thingforge Originals,
/// one per signed-in site, NASA's and Thingforge's other lists lower down), Continue into
/// Library, and Browse by Category, which opens Search. No search field here: the Search tab
/// is Discover's search. Works with no printer and no projects (D-36); with a printer, every
/// card says whether it fits.
struct DiscoverView: View {
    var model: DiscoverModel = .shared
    @Environment(\.workspaceLayout) private var layout
    @Environment(AppRouter.self) private var router
    @Environment(\.openHelp) private var openHelp
    private let signInTip = DiscoverSignInTip()
    private let tourTip = TourStartTip()
    /// Whether each tip is drawn: TipKit decides, and a hidden `TipView` has no height. The
    /// space under a tip follows it, outside its card, so a closed tip leaves no gap.
    @State private var showsTour = false
    @State private var showsSignIn = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                switch model.home {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity, minHeight: 240)
                case .loaded:
                    let home = model.shelves
                    // The tips scroll with the page, inline at its top.
                    VStack(alignment: .leading, spacing: 0) {
                        TipView(OverhaulSwitch.rebuilt.isOn ? TipsSetting.tour.currentTip as? TourStartTip : tourTip) { _ in
                            tourTip.invalidate(reason: .actionPerformed)
                            openHelp(.gettingStarted)
                        }
                        .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { showsTour = $0 }
                        .padding(.horizontal, margin)
                        .padding(.bottom, showsTour ? Tokens.Spacing.xl : 0)
                        if model.invitesSignIn {
                            TipView(signInTip) { _ in
                                signInTip.invalidate(reason: .actionPerformed)
                                DiscoverSourcesRequest.shared.open()
                            }
                            .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { showsSignIn = $0 }
                            .padding(.horizontal, margin)
                            .padding(.bottom, showsSignIn ? Tokens.Spacing.xl : 0)
                        }
                        if !home.heroes.isEmpty { heroes(home.heroes) }
                    }
                    if let featured = home.featured { shelf(featured) }
                    if let originals = home.originals { shelf(originals) }
                    continueShelf
                    ForEach(home.sites) { shelf($0) }
                    ForEach(home.more) { shelf($0) }
                    savedShelf
                    browseByCategory
                    fromTheWeb
                    footer
                }
            }
            .padding(.vertical, Tokens.Spacing.l)
        }
        .catalogDestinations(model)
        .discoverSourcesSheet(active: router.tab == .discover)
        .task { await model.load() }
        .refreshable { await model.load() }
        .onReceive(NotificationCenter.default.publisher(for: SharedImports.didFile)) { _ in
            Task { await model.refreshPersonal() }
        }
    }

    private var compact: Bool { layout == .compact }
    private var margin: CGFloat { compact ? Tokens.Spacing.l : Tokens.Spacing.xl }
    /// Heroes across: one on iPhone, three on a full iPad (round 3, 10.5).
    private var heroesAcross: Int {
        switch layout {
        case .compact: 1
        case .medium: 2
        default: 3
        }
    }
    /// Cards across: a fixed width that peeks the next card on iPhone; a shelf of six on a full iPad.
    private var cardsAcross: Int? {
        switch layout {
        case .compact: nil
        case .medium: 4
        default: DiscoverHomeContent.shelfLength
        }
    }

    // MARK: Heroes

    private func heroes(_ stories: [CatalogStory]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Tokens.Spacing.m) {
                ForEach(stories) { story in
                    NavigationLink(value: CatalogRoute.item(story.item)) { StoryCard(story: story, model: model) }
                        .buttonStyle(.plain)
                        .containerRelativeFrame(.horizontal, count: heroesAcross, spacing: Tokens.Spacing.m)
                }
            }
            .scrollTargetLayout()
        }
        .safeAreaPadding(.horizontal, margin)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }

    // MARK: Shelves

    private func header(_ title: String, subtitle: String?, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(title).font(.title2.bold())
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing()
        }
        .padding(.horizontal, margin)
    }

    private func cards<Card: View>(_ items: [CatalogItem], @ViewBuilder card: @escaping (CatalogItem) -> Card) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Tokens.Spacing.l) {
                ForEach(items) { item in
                    if let across = cardsAcross {
                        card(item).containerRelativeFrame(.horizontal, count: across, spacing: Tokens.Spacing.l)
                    } else {
                        card(item).frame(width: 168)
                    }
                }
            }
            .scrollTargetLayout()
        }
        .safeAreaPadding(.horizontal, margin)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }

    private func catalogCards(_ items: [CatalogItem]) -> some View {
        cards(items) { item in
            NavigationLink(value: CatalogRoute.item(item)) { CatalogCard(item: item, model: model) }
                .buttonStyle(.plain)
        }
    }

    private func shelf(_ shelf: DiscoverHomeContent.Shelf) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            header(shelf.title, subtitle: shelf.subtitle) {
                if let seeAll = shelf.seeAll { NavigationLink("See All", value: seeAll) }
            }
            catalogCards(shelf.items)
        }
    }

    /// The person's latest projects; each opens in Library (round 3: Continue replaces Recent projects).
    @ViewBuilder private var continueShelf: some View {
        if !model.recentProjects.isEmpty {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                header(String(localized: "Continue"), subtitle: nil) {
                    Button("Library") { router.showLibrary(.all) }
                }
                cards(model.recentProjects) { item in
                    Button {
                        if let url = item.pageURL { router.show(project: url) } else { router.showLibrary(.all) }
                    } label: { CatalogCard(item: item, model: model) }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private var savedShelf: some View {
        if !model.savedItems.isEmpty {
            let title = String(localized: "Saved")
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                header(title, subtitle: nil) {
                    NavigationLink("See All", value: CatalogRoute.list(title: title, source: .saved, query: CatalogQuery()))
                }
                catalogCards(Array(model.savedItems.prefix(DiscoverHomeContent.shelfLength)))
            }
        }
    }

    // MARK: Categories and the rest

    /// Categories live in Search now (round 3, 10.1): one row that opens Search's Browse page.
    private var browseByCategory: some View {
        Button {
            router.tab = .search
        } label: {
            HStack(spacing: Tokens.Spacing.m) {
                Image(systemName: "square.grid.2x2")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text("Browse by Category").font(.headline).foregroundStyle(.primary)
                    Text(categoryLine).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(Tokens.Spacing.l)
            .background(.background.secondary, in: .rect(cornerRadius: Tokens.Radius.l))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens Search"))
        .padding(.horizontal, margin)
    }

    private var categoryLine: String {
        let names = model.categories.prefix(4).map(\.category.title)
        guard !names.isEmpty else { return String(localized: "Opens Search") }
        return String(localized: "Opens Search: \(names.formatted(.list(type: .and, width: .narrow)))…")
    }

    private var fromTheWeb: some View {
        GroupBox {
            Text("Found a model on Printables, MakerWorld or another site? Share its page from Safari to Thingforge: it lands in your Library with its source, creator and licence.")
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("From other sites", systemImage: "square.and.arrow.up")
        }
        .padding(.horizontal, margin)
    }

    @ViewBuilder private var footer: some View {
        if let updated = model.featuredUpdated {
            Text("Featured list updated \(updated.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt))). Pictures and downloads come straight from each model's source.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, margin)
        }
    }
}

/// See All for a shelf drawn from several sources: its items as a grid.
struct CatalogShelfView: View {
    let title: String
    let items: [CatalogItem]
    let model: DiscoverModel

    var body: some View {
        ScrollView {
            CatalogGrid(items: items, model: model).padding(Tokens.Spacing.l)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The story card at the top: a picture, a kicker, a headline, a line of text.
struct StoryCard: View {
    let story: CatalogStory
    let model: DiscoverModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CatalogArtwork(item: story.item, model: model, aspect: 16 / 10)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                if let kicker = story.kicker {
                    Text(kicker.uppercased()).font(.caption.bold()).foregroundStyle(.secondary)
                }
                Text(story.title).font(.title3.bold()).foregroundStyle(.primary)
                Text(story.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.background.secondary)
        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Discover") {
    let model = DiscoverModel(savedFile: nil, projects: { [] })
    model.loadsImages = false
    return NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }
        .environment(AppRouter())
}

/// The tour's first tip, on Discover once the welcome has closed.
struct TourStartTip: Tip {
    var id: String { "tour.start" }
    var title: Text { Text("Each tab works on its own") }
    var message: Text? { Text("Find models here, make your own in Create, keep them in Library. None needs the others.") }
    var image: Image? { Image(systemName: "square.grid.2x2") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Welcome.$seen) { $0 }]
    }
}

/// The invitation to sign in to other sites, near the top of Discover and Search while sites
/// can be reached and none is signed in. Settings › Discover › Sources brings it back once
/// closed (forge D-33 update, D-59).
struct DiscoverSignInTip: Tip {
    @Parameter(.transient) static var needsSignIn: Bool = false

    var id: String { "discover.signIn" }
    var title: Text { Text("See models from MyMiniFactory and Thingiverse") }
    var message: Text? { Text("Sign in to each site to browse and search it here. Optional.") }
    var image: Image? { Image(systemName: "person.crop.circle.badge.plus") }
    var actions: [Action] { [Action(id: "signIn", title: String(localized: "Sign In"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.$needsSignIn) { $0 }]
    }

    /// Follows the sites: sites are offered and none is signed in.
    @MainActor static func update(sites: DiscoverSites = .shared) {
        let needs = !sites.sites.isEmpty && sites.on.isEmpty
        if needsSignIn != needs { needsSignIn = needs }
    }
}

#Preview("No site signed in") {
    let model = DiscoverModel(savedFile: nil, projects: { [] }, offeredSites: ["MyMiniFactory", "Thingiverse"])
    model.loadsImages = false
    return NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }
        .environment(AppRouter())
}
