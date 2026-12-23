// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import CatalogKitApple
import SwiftUI
import Testing
import UIKit
@testable import ModelViewer
@testable import Forge

/// The rebuilt Discover, model page and Search, one picture per core view for the overhaul's
/// Phase 2 review (`docs/ui/screens.md`, D1, D2 and D3; forge#212): Discover's home (and at
/// accessibility text), a category, the model page and a link-only one, Search's landing with
/// recent searches, its results and no results. The sites are the previews' made-up ones, which
/// answer at once; nothing loads over the network. References are
/// `Snapshots/overhaul-discover-*.png`.
@Suite("Overhaul Discover snapshots", .serialized) @MainActor
struct OverhaulDiscoverSnapshotTests {
    /// Renders after `frames` frames, so the made-up sites' answers are in, and once `isReady`
    /// says what's drawn off the main actor is done.
    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String, frames: Int = 30,
                          isReady: @escaping @MainActor () -> Bool = { true }) async throws {
        var drawn = 0
        let view = view
            .environment(\.locale, Locale(identifier: "en_US"))
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            .environment(ProjectsStore.shared)
            .environment(LibraryDetails.shared)
        let image = try await AppSnapshot.render(view, in: layout) {
            drawn += 1
            return drawn > frames && isReady()
        }
        try AppSnapshot.assert(image, named: "overhaul-discover-\(name)-\(layout.name)")
    }

    // MARK: D2: Discover

    @Test("Discover's home", arguments: [Snapshot.Layout.compact, .compactAX])
    func home(_ layout: Snapshot.Layout) async throws {
        try await snapshot(DiscoverHomePreview(.twoSites), layout, "home")
    }

    @Test("A category page")
    func category() async throws {
        try await snapshot(DiscoverHomePreview(.twoSites, page: .category), .compact, "category")
    }

    // MARK: D1: the model page

    /// The Original is built by Sampo3D's core and drawn on the device, both off the main actor:
    /// wait for its picture, which a slow runner draws after the 30th frame.
    @Test("The model page, an Original with its sizes")
    func modelPage() async throws {
        let drawn = ModelSnapshot.finishedCount
        try await snapshot(ModelPagePreview(.original), .compact, "model-page") { ModelSnapshot.finishedCount > drawn }
    }

    /// An Original's sizes in the order the Originals listed them, each with its hint: the page's
    /// own snapshot stops at the card's top, where a row moving wouldn't show.
    @Test("An Original's sizes", arguments: ["round-spacer", "cone"])
    func originalSizes(_ key: String) async throws {
        let item = try #require(try CatalogContent.bundled().originals.first { $0.id.key == key })
        let original = try #require(BuiltOriginal(item))
        let work = ModelPageWork()
        work.values = original.presetSizes
        let view = ScrollView { ModelSizesView(original: original, work: work).padding() }
            .background(Color(.systemGroupedBackground))
        try await snapshot(view, .compact, "original-sizes-\(key)", frames: 3)
    }

    /// On a model with its site in place, which answers with the listing it already has: the
    /// preview's model has no sites, so its page says the listing couldn't be read.
    @Test("The model page for a link-only model")
    func modelPageLinkOnly() async throws {
        let discover = DiscoverModel(savedFile: nil, projects: { [] }, sites: [ListingSite(items: [LinkOnlyPage.item])])
        discover.bedOverride = ("Ender 3 Pro", Dimensions(x: 220, y: 220, z: 250))
        try await snapshot(LinkOnlyPage(discover: discover), .compact, "model-page-link-only")
    }

    // MARK: D3: Search

    @Test("Search's landing, with recent searches")
    func searchLanding() async throws {
        UserDefaults.standard.set(SearchRecents(["benchy", "cable clip", "headphone stand", "planter"]).rawValue,
                                  forKey: SearchRecents.key)
        defer { UserDefaults.standard.removeObject(forKey: SearchRecents.key) }
        try await snapshot(SearchHost(text: ""), .compact, "search-landing")
    }

    @Test("Search's results")
    func searchResults() async throws {
        defer { UserDefaults.standard.removeObject(forKey: SearchRecents.key) }
        try await snapshot(SearchHost(text: "Stand"), .compact, "search-results", frames: 60)
    }

    @Test("Search with no results")
    func searchNoResults() async throws {
        defer { UserDefaults.standard.removeObject(forKey: SearchRecents.key) }
        let model = SearchPreviewState.noResults.model
        let empty = DiscoverModel(savedFile: nil, projects: { [] }, sites: [ListingSite(items: [])],
                                  offeredSites: ["MyMiniFactory", "Thingiverse"])
        empty.loadsImages = false
        empty.bedOverride = model.bedOverride
        try await snapshot(SearchHost(text: "zzyzx", model: empty), .compact, "search-no-results", frames: 60)
    }
}

/// The rebuilt Search in its own stack, as `SearchPreview` hosts it, with one made-up site that
/// answers: the previews' streaming state has a second site that never does, and their site
/// answers every query with its whole list.
private struct SearchHost: View {
    @State var text: String
    @State var model = SearchPreviewState.signedIn.model
    @State private var sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                             defaults: UserDefaults(suiteName: "overhaul-search") ?? .standard)
    @State private var request = DiscoverSourcesRequest()
    @State private var router = AppRouter()

    var body: some View {
        NavigationStack {
            SearchPageView(text: $text, model: model, router: router, sites: sites, sourcesRequest: request, projects: .shared,
                           printers: PrinterLibrary(records: []), browseState: SearchPreviewState.signedIn.browseState)
                .navigationTitle(Text(verbatim: "Search"))
        }
        .modifier(AppSearchField(place: .tabView, text: $text, prompt: Text(verbatim: "Models, Library, Printer and Help")))
        .task { await model.load() }
        .environment(router)
    }
}

/// The previews' link-only model on its page, in its own stack.
private struct LinkOnlyPage: View {
    let discover: DiscoverModel
    @State private var sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                             defaults: UserDefaults(suiteName: "overhaul-model-page") ?? .standard)

    @MainActor static var item: CatalogItem {
        guard case .catalog(let item) = ModelPagePreviewSample.linkOnly.route(in: DiscoverModel(savedFile: nil, projects: { [] }))
        else { preconditionFailure("The link-only sample is a catalog model") }
        return item
    }

    var body: some View {
        NavigationStack {
            ModelPageView(route: .catalog(Self.item), discover: discover, projects: .shared, sites: sites)
        }
        .environment(AppRouter())
    }
}

/// MyMiniFactory as a made-up site that answers every query with `items`, and every key with
/// the first of them.
private struct ListingSite: CatalogProvider {
    let items: [CatalogItem]
    var source: CatalogSource { CatalogSource(id: "myminifactory", name: "MyMiniFactory", kind: .site) }
    var capabilities: CatalogCapabilities { [.search, .network] }

    func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage { CatalogPage(items: items) }

    func item(_ key: String) async throws -> CatalogItem {
        guard let item = items.first else { throw CatalogError.notFound }
        return item
    }
}
