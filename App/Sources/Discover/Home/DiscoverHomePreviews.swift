// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import CatalogKit
import CatalogKitApple
import ForgeUI
import SwiftUI

// Discover's home, a list, Saved empty and a category, at every layout class, compact height
// and an accessibility size: two sites signed in, none signed in, a failed site, offline, empty
// and loading.

/// A site for previews: it answers with a home like MyMiniFactory's, fails, or never answers.
struct DiscoverPreviewSite: CatalogProvider {
    enum Behavior: Sendable { case answers, fails(CatalogError), hangs }

    let source: CatalogSource
    let behavior: Behavior
    var capabilities: CatalogCapabilities { [.home, .search, .browse, .network] }

    init(_ name: String, _ behavior: Behavior = .answers) {
        source = CatalogSource(id: CatalogSourceID(rawValue: name.lowercased()), name: name, kind: .site)
        self.behavior = behavior
    }

    private var items: [CatalogItem] {
        ["Shelf Bracket", "Grip Knob", "Headphone Stand", "Gear Coaster", "Twist Planter", "Tidy Box", "Pen Cup"].map { title in
            CatalogItem(id: .init(source: source.id, key: title.lowercased()), title: title, creator: CatalogCreator(name: "Ada Maker"),
                        license: CatalogLicense(id: "CC-BY-4.0", name: "CC BY 4.0"),
                        dimensions: Dimensions(x: 80, y: 60, z: 40), categories: ["household"])
        }
    }

    func home() async throws -> CatalogHome {
        switch behavior {
        case .answers:
            return CatalogHome(sections: [
                CatalogSection(id: "\(source.id.rawValue).featured", source: source.id, title: "Featured on \(source.name)",
                               items: Array(items.prefix(4)), seeAll: CatalogQuery(collection: "featured")),
                CatalogSection(id: "\(source.id.rawValue).new", source: source.id, title: "New on \(source.name)", items: items,
                               seeAll: CatalogQuery(sort: .newest)),
            ])
        case .fails(let error):
            throw error
        case .hangs:
            try await Task.sleep(for: .seconds(3600))
            return CatalogHome()
        }
    }

    func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        if case .fails(let error) = behavior { throw error }
        return CatalogPage(items: items)
    }

    func item(_ key: String) async throws -> CatalogItem {
        guard let item = items.first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}

enum DiscoverHomePreviewState {
    case twoSites, noSiteSignedIn, failedSite, offline, empty, loading

    @MainActor var model: DiscoverModel {
        let model: DiscoverModel
        switch self {
        case .twoSites:
            model = DiscoverModel(savedFile: nil, projects: { [] },
                                  sites: [DiscoverPreviewSite("MyMiniFactory"), DiscoverPreviewSite("Thingiverse")])
        case .noSiteSignedIn:
            model = DiscoverModel(savedFile: nil, projects: { [] }, offeredSites: ["MyMiniFactory", "Thingiverse"])
        case .failedSite:
            model = DiscoverModel(savedFile: nil, projects: { [] },
                                  sites: [DiscoverPreviewSite("MyMiniFactory"), DiscoverPreviewSite("Thingiverse", .fails(.needsSignIn))])
        case .offline:
            model = DiscoverModel(content: nil, savedFile: nil, projects: { [] }, sites: [DiscoverPreviewSite("Thingiverse", .fails(.timedOut))])
        case .empty:
            model = DiscoverModel(content: nil, savedFile: nil, projects: { [] }, offeredSites: ["MyMiniFactory"])
        case .loading:
            model = DiscoverModel(savedFile: nil, projects: { [] }, sites: [DiscoverPreviewSite("Thingiverse", .hangs)])
        }
        model.loadsImages = false
        model.bedOverride = ("Ender 3 Pro", Dimensions(x: 220, y: 220, z: 250))
        return model
    }
}

/// A page of the rebuilt Discover in its own stack, at a layout class.
struct DiscoverHomePreview: View {
    enum Page { case home, list, savedEmpty, category }

    let page: Page
    let layout: WorkspaceLayout
    let compactHeight: Bool
    @State private var model: DiscoverModel
    @State private var sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                             defaults: UserDefaults(suiteName: "discover-home-preview") ?? .standard)
    @State private var request = DiscoverSourcesRequest()
    @Namespace private var zoom

    init(_ state: DiscoverHomePreviewState = .twoSites, page: Page = .home, _ layout: WorkspaceLayout = .compact,
         compactHeight: Bool = false) {
        self.page = page
        self.layout = layout
        self.compactHeight = compactHeight
        _model = State(initialValue: state.model)
    }

    var body: some View {
        NavigationStack {
            content.navigationTitle(Text(verbatim: "Discover"))
        }
        .environment(AppRouter())
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
        .environment(\.verticalSizeClass, compactHeight ? .compact : .regular)
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .home:
            DiscoverHomeView(model: model, sites: sites, sourcesRequest: request, projects: .shared)
        case .list:
            CatalogListPageView(title: "New on MyMiniFactory", source: "myminifactory", query: CatalogQuery(sort: .newest), model: model,
                                sites: sites, zoom: zoom)
        case .savedEmpty:
            CatalogListPageView(title: "Saved", source: .saved, query: CatalogQuery(), model: model, sites: sites, zoom: zoom)
        case .category:
            CategoryPageView(category: CatalogCategory(id: "household", title: "Household"), model: model, sites: sites,
                             sourcesRequest: request, zoom: zoom)
        }
    }
}

#Preview("Home · two sites · compact") { DiscoverHomePreview(.twoSites) }
#Preview("Home · two sites · medium") { DiscoverHomePreview(.twoSites, .medium) }
#Preview("Home · two sites · expanded") { DiscoverHomePreview(.twoSites, .expanded) }
#Preview("Home · two sites · large") { DiscoverHomePreview(.twoSites, .large) }
#Preview("Home · two sites · compact height") { DiscoverHomePreview(.twoSites, .medium, compactHeight: true) }
#Preview("Home · two sites · AX5") { DiscoverHomePreview(.twoSites).dynamicTypeSize(.accessibility5) }
#Preview("Home · no site signed in") { DiscoverHomePreview(.noSiteSignedIn) }
#Preview("Home · a failed site") { DiscoverHomePreview(.failedSite) }
#Preview("Home · a failed site · AX5") { DiscoverHomePreview(.failedSite).dynamicTypeSize(.accessibility5) }
#Preview("Home · offline") { DiscoverHomePreview(.offline) }
#Preview("Home · empty") { DiscoverHomePreview(.empty) }
#Preview("Home · loading") { DiscoverHomePreview(.loading) }
#Preview("List · compact") { DiscoverHomePreview(.twoSites, page: .list) }
#Preview("List · expanded") { DiscoverHomePreview(.twoSites, page: .list, .expanded) }
#Preview("List · AX5") { DiscoverHomePreview(.twoSites, page: .list).dynamicTypeSize(.accessibility5) }
#Preview("Saved, empty") { DiscoverHomePreview(.twoSites, page: .savedEmpty) }
#Preview("Category · compact") { DiscoverHomePreview(.twoSites, page: .category) }
#Preview("Category · expanded") { DiscoverHomePreview(.twoSites, page: .category, .expanded) }
#Preview("Category · AX5") { DiscoverHomePreview(.twoSites, page: .category).dynamicTypeSize(.accessibility5) }
#endif
