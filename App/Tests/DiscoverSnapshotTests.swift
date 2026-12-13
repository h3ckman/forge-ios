// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ProjectFormat
import SwiftUI
import Testing
import UIKit
import ForgeUI
@testable import Forge

/// Discover at every layout class (forge D-25, D-33): the home (its top, scrolled to the end,
/// with no site signed in, and with two sites signed in), an Original's page with its sizes, a
/// Featured model's page with a printer to fit against, and Saved when empty. Pictures stay
/// placeholders so nothing depends on the network. References are `Snapshots/discover-*.png`.
@Suite("Discover snapshots", .serialized) @MainActor
struct DiscoverSnapshotTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        let regular: Bool
        var layout: WorkspaceLayout
        var accessibilityText = false
        var dark = false
        var testDescription: String { name }
    }

    nonisolated static let cases: [Case] = [
        Case(name: "compact", size: CGSize(width: 393, height: 852), regular: false, layout: .compact),
        Case(name: "medium", size: CGSize(width: 744, height: 1133), regular: true, layout: .medium),
        Case(name: "expanded", size: CGSize(width: 1180, height: 820), regular: true, layout: .expanded),
        Case(name: "large", size: CGSize(width: 1366, height: 1024), regular: true, layout: .large),
        Case(name: "compact-ax", size: CGSize(width: 393, height: 852), regular: false, layout: .compact, accessibilityText: true),
        Case(name: "compact-dark", size: CGSize(width: 393, height: 852), regular: false, layout: .compact, dark: true),
    ]

    private func model(printer: Bool = false) async -> DiscoverModel {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.loadsImages = false
        if printer { model.bedOverride = ("Ender-3 Pro", Dimensions(x: 220, y: 220, z: 250)) }
        await model.load()
        return model
    }

    /// The home as round 3 draws it: two sites signed in, a printer, two projects to continue.
    private func signedInModel() async -> DiscoverModel {
        let projects = [Project(url: URL(fileURLWithPath: "/tmp/Desk tidy"), name: "Desk tidy", files: [], isForgeProject: true),
                        Project(url: URL(fileURLWithPath: "/tmp/Rover wheel"), name: "Rover wheel", files: [], isForgeProject: true)]
        let model = DiscoverModel(savedFile: nil, projects: { projects }, sites: [FakeSite.myMiniFactory, FakeSite.thingiverse],
                                  offeredSites: ["MyMiniFactory", "Thingiverse"])
        model.loadsImages = false
        model.bedOverride = ("Ender-3 Pro", Dimensions(x: 220, y: 220, z: 250))
        await model.load()
        return model
    }

    /// Sites can be reached but none is signed in: the sign-in card shows.
    private func notSignedInModel() async -> DiscoverModel {
        let model = DiscoverModel(savedFile: nil, projects: { [] }, offeredSites: ["MyMiniFactory", "Thingiverse"])
        model.loadsImages = false
        await model.load()
        return model
    }

    private func snapshot(_ view: some View, _ c: Case, _ name: String, scrolledToEnd: Bool = false) async throws {
        let view = view
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = scrolledToEnd
            ? try await Self.renderScrolledToEnd(view, size: c.size, regular: c.regular, dark: c.dark)
            : try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular, dark: c.dark)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "discover-\(name)-\(c.name)")
    }

    private func home(_ model: DiscoverModel) -> some View {
        NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }
    }

    @Test("The home, two sites signed in", arguments: cases)
    func home(_ c: Case) async throws {
        try await snapshot(home(await signedInModel()), c, "home")
    }

    @Test("The home, scrolled to the end", arguments: cases)
    func homeScrolled(_ c: Case) async throws {
        try await snapshot(home(await signedInModel()), c, "home-scrolled", scrolledToEnd: true)
    }

    @Test("The home, no site signed in", arguments: cases)
    func homeNotSignedIn(_ c: Case) async throws {
        try await snapshot(home(await notSignedInModel()), c, "home-signin")
    }

    @Test("The home, no sites in this build", arguments: [cases[0], cases[2]])
    func homeThingforgeOnly(_ c: Case) async throws {
        try await snapshot(home(await model()), c, "home-thingforge")
    }

    /// Like `WorkspaceSnapshotTests.render`, then scrolls the page to its end before drawing.
    static func renderScrolledToEnd(_ view: some View, size: CGSize, regular: Bool, dark: Bool) async throws -> UIImage {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.verticalSizeClass = size.height < 480 ? .compact : .regular
        host.traitOverrides.userInterfaceStyle = dark ? .dark : .light
        window.rootViewController = host
        window.isHidden = false
        try await Task.sleep(for: .seconds(1.5))
        let page = try #require(scrollViews(in: window).filter { $0.contentSize.height > $0.bounds.height }
            .max { $0.bounds.height < $1.bounds.height })
        // A lazy page grows as it scrolls; keep going until the end stays put.
        for _ in 0..<6 {
            let end = CGPoint(x: 0, y: max(0, page.contentSize.height - page.bounds.height + page.adjustedContentInset.bottom))
            page.setContentOffset(end, animated: false)
            try await Task.sleep(for: .seconds(0.4))
        }
        try await Task.sleep(for: .seconds(0.6))
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { _ in _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        window.isHidden = true
        return image
    }

    private static func scrollViews(in view: UIView) -> [UIScrollView] {
        (view as? UIScrollView).map { [$0] } ?? [] + view.subviews.flatMap(scrollViews)
    }

    @Test("An Original's page", arguments: cases)
    func original(_ c: Case) async throws {
        let model = await model()
        let spacer = try #require(model.content?.originals.first { $0.id.key == "round-spacer" })
        try await snapshot(NavigationStack { CatalogItemView(item: spacer, model: model) }, c, "original")
    }

    @Test("A Featured model's page with a printer", arguments: cases)
    func featured(_ c: Case) async throws {
        let model = await model(printer: true)
        let jwst = try #require(model.content?.featured.items.first { $0.id.key == "nasa-jwst" })
        try await snapshot(NavigationStack { CatalogItemView(item: jwst, model: model) }, c, "featured")
    }

    @Test("Saved, empty", arguments: [cases[0], cases[2]])
    func savedEmpty(_ c: Case) async throws {
        let model = await model()
        try await snapshot(NavigationStack { CatalogListView(title: "Saved", source: .saved, query: CatalogQuery(), model: model) }, c, "saved-empty")
    }
}

@Suite("Discover") @MainActor
struct DiscoverTests {
    @Test func homeHasStoriesRowsAndCategories() async throws {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        await model.load()
        guard case .loaded(let home) = model.home else { Issue.record("not loaded"); return }
        #expect(!home.stories.isEmpty)
        #expect(home.sections.contains { $0.source == .originals })
        #expect(model.categories.contains { $0.id == "calibration" })
    }

    @Test func savingTogglesAndShowsInSaved() async throws {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        await model.load()
        let cube = try #require(model.content?.originals.first)
        await model.toggleSaved(cube)
        #expect(model.isSaved(cube))
        await model.toggleSaved(cube)
        #expect(!model.isSaved(cube))
    }

    @Test func shapesBecomePlateObjectsCenteredOnTheirBounds() throws {
        let cube = try #require(try CatalogContent.bundled().originals.first { $0.id.key == "calibration-cube" })
        let recipe = try #require(cube.shape)
        let objects = CatalogActions.objects(for: recipe, values: ["width": 30], name: "Cube")
        let bounds = try #require(objects.first?.mesh.bounds)
        #expect(abs(bounds.size.x - 30) < 0.001 && abs(bounds.size.z - 20) < 0.001)
        #expect(abs(bounds.center.z) < 0.001)
    }

    @Test func searchFindsCatalogueAndProjectsBySource() async {
        let project = Project(url: URL(fileURLWithPath: "/tmp/Spacer test"), name: "Spacer test", files: [], isForgeProject: true)
        let model = DiscoverModel(savedFile: nil, projects: { [project] })
        let results = await model.catalog.search.search(CatalogQuery(text: "spacer"))
        #expect(results.groups.map(\.id) == [.originals, .recent])
        #expect(results.groups.first?.items.first?.id.key == "round-spacer")
        #expect(SearchView.explain(.needsSignIn, source: CatalogSource(id: "mmf", name: "MyMiniFactory", kind: .site)).contains("MyMiniFactory"))
    }

    @Test func fitUsesTheSelectedBed() {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.bedOverride = ("Mini", Dimensions(x: 180, y: 180, z: 180))
        #expect(model.fit(Dimensions(x: 189.9, y: 117.3, z: 108.5)) == .tooBig)
        #expect(model.fit(Dimensions(x: 100, y: 100, z: 100)) == .fits)
    }
}

@Suite("Discover's home") @MainActor
struct DiscoverHomeTests {
    private func content(sites: [any CatalogProvider] = []) async -> DiscoverHomeContent {
        let model = DiscoverModel(savedFile: nil, projects: { [] }, sites: sites)
        await model.load()
        return model.shelves
    }

    @Test func thingforgeAloneMixesNASAWithAnOriginal() async throws {
        let home = await content()
        #expect(home.heroes.first?.item.id.source == .featured)
        #expect(home.heroes.contains { $0.item.id.source == .originals })
        #expect(home.heroes.count <= DiscoverHomeContent.heroCount)
        let featured = try #require(home.featured)
        #expect(featured.items.count == DiscoverHomeContent.shelfLength)
        #expect(home.originals?.items.count == DiscoverHomeContent.shelfLength)
        #expect(home.originals?.seeAll != nil)
        #expect(home.sites.isEmpty)
        #expect(home.more.contains { $0.title == "Space, from NASA" })
        #expect(home.more.allSatisfy { $0.items.count <= DiscoverHomeContent.shelfLength })
    }

    @Test func heroesAndFeaturedTakeTurnsAcrossSources() async throws {
        let home = await content(sites: [FakeSite.myMiniFactory, FakeSite.thingiverse])
        #expect(home.heroes.prefix(3).map(\.item.id.source) == ["myminifactory", .featured, "thingiverse"])
        #expect(home.heroes.first?.kicker == "From MyMiniFactory")
        let featured = try #require(home.featured)
        #expect(featured.items.prefix(3).map(\.id.source) == [.featured, "myminifactory", "thingiverse"])
        #expect(featured.items.count == DiscoverHomeContent.shelfLength)
        guard case .shelf(_, let all)? = featured.seeAll else { Issue.record("Featured's See All isn't the mixed list"); return }
        #expect(all.count > DiscoverHomeContent.shelfLength)
        #expect(home.sites.map(\.title) == ["New on MyMiniFactory", "Popular on Thingiverse"])
        #expect(!home.more.contains { $0.id.hasPrefix("myminifactory") || $0.id.hasPrefix("thingiverse") })
    }

    @Test func invitesSignInOnlyWhenSitesCanBeReachedAndNoneIsSignedIn() {
        #expect(!DiscoverModel(savedFile: nil, projects: { [] }).invitesSignIn)
        #expect(DiscoverModel(savedFile: nil, projects: { [] }, offeredSites: ["MyMiniFactory"]).invitesSignIn)
        #expect(!DiscoverModel(savedFile: nil, projects: { [] }, sites: [FakeSite.myMiniFactory], offeredSites: ["MyMiniFactory"]).invitesSignIn)
    }

    @Test func interleaveTakesOneFromEachInTurn() {
        #expect(DiscoverHomeContent.interleave([[1, 2, 3], [10], [20, 21]]) == [1, 10, 20, 2, 21, 3])
    }

    @Test func continueShowsAShelfOfProjects() async {
        let projects = (1...9).map { Project(url: URL(fileURLWithPath: "/tmp/p\($0)"), name: "P\($0)", files: [], isForgeProject: true) }
        let model = DiscoverModel(savedFile: nil, projects: { projects })
        await model.refreshPersonal()
        #expect(model.recentProjects.count == DiscoverHomeContent.shelfLength)
    }
}

/// A signed-in site with a home like MyMiniFactory's or Thingiverse's: its picks and one more row.
struct FakeSite: CatalogProvider {
    let source: CatalogSource
    let picks: [CatalogItem]
    let other: (title: String, items: [CatalogItem])
    var capabilities: CatalogCapabilities { [.home, .search, .browse, .network] }

    static let myMiniFactory = FakeSite(id: "myminifactory", name: "MyMiniFactory", license: "CC BY", other: "New on MyMiniFactory",
                                        picks: ["Shelf Bracket Set", "Grip Knob", "Headphone Stand", "Gear Coaster"],
                                        more: ["Twist Planter", "Headphone Stand", "Shelf Bracket Set", "Grip Knob", "Gear Coaster", "Tidy Box", "Pen Cup"])
    static let thingiverse = FakeSite(id: "thingiverse", name: "Thingiverse", license: "CC BY-SA", other: "Popular on Thingiverse",
                                      picks: ["A Planter That Twists", "Cable Clip", "Spiral Vase"],
                                      more: ["Cable Clip", "Spiral Vase", "Desk Gear", "Tool Box", "Wall Hook", "Ribbed Planter", "Phone Stand"])

    init(id: CatalogSourceID, name: String, license: String, other: String, picks: [String], more: [String]) {
        source = CatalogSource(id: id, name: name, kind: .site)
        func item(_ title: String) -> CatalogItem {
            let key = title.lowercased().replacingOccurrences(of: " ", with: "-")
            return CatalogItem(id: .init(source: id, key: key), title: title, creator: CatalogCreator(name: "Maker \(title.count)"),
                               license: CatalogLicense(id: license, name: license),
                               images: [CatalogImage(url: URL(string: "https://example.invalid/\(key).jpg")!)],
                               dimensions: Dimensions(x: 80, y: 60, z: 40))
        }
        self.picks = picks.map(item)
        self.other = (other, more.map(item))
    }

    func home() async throws -> CatalogHome {
        CatalogHome(sections: [
            CatalogSection(id: "\(source.id.rawValue).featured", source: source.id, title: "Featured on \(source.name)", items: picks,
                           seeAll: CatalogQuery(collection: "featured")),
            CatalogSection(id: "\(source.id.rawValue).other", source: source.id, title: other.title, items: other.items,
                           seeAll: CatalogQuery(sort: .newest)),
        ])
    }

    func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        CatalogPage(items: query.collection == "featured" ? picks : other.items)
    }

    func item(_ key: String) async throws -> CatalogItem {
        guard let item = (picks + other.items).first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}
