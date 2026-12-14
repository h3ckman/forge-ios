// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import CatalogKit

@Suite("Bundled content")
struct ContentTests {
    @Test func featuredAndOriginalsLoad() throws {
        let content = try CatalogContent.bundled()
        #expect(content.featured.items.count >= 9)
        #expect(!content.featured.stories.isEmpty)
        #expect(content.originals.count >= 7)
        #expect(content.categories.contains { $0.id == "calibration" })
    }

    @Test func everyItemHasALicenceACreatorAndKnownCategories() throws {
        let content = try CatalogContent.bundled()
        let categories = Set(content.categories.map(\.id))
        for item in content.featured.items + content.originals {
            #expect(item.license.isKnown, "\(item.id)")
            #expect(item.creator != nil, "\(item.id)")
            #expect(!item.categories.isEmpty && item.categories.allSatisfy(categories.contains), "\(item.id)")
        }
    }

    @Test func featuredItemsLinkTheirFilesAndPages() throws {
        for item in try CatalogContent.bundled().featured.items {
            #expect(item.access == .download)
            #expect(item.pageURL != nil)
            #expect(!item.images.isEmpty)
            #expect(item.files.allSatisfy { $0.url.scheme == "https" && $0.format == "stl" })
            #expect(item.printSize != nil, "\(item.id) has no size")
        }
    }

    @Test func originalsBuildWithTheirDefaults() throws {
        for item in try CatalogContent.bundled().originals where item.files.isEmpty {
            let shape = try #require(item.shape, "\(item.id) has neither files nor a shape")
            #expect(item.access == .build)
            #expect(shape.problems(shape.defaults).isEmpty, "\(item.id)")
            let mesh = shape.mesh(shape.defaults, segments: 32)
            #expect(mesh.isWatertight, "\(item.id)")
            #expect(mesh.volume > 0, "\(item.id)")
        }
    }

    @Test func presetOriginalsNameTheirGenerator() throws {
        let originals = try CatalogContent.bundled().originals
        let bins = try #require(originals.first { $0.id.key == "gridfinity-bins" })
        #expect(bins.generator?.id == "gridfinity-bin")
        #expect(!bins.files.isEmpty)  // the prebuilt files work without the generator
    }

    @Test func designedOriginalsDownloadFromForge() async throws {
        let content = try CatalogContent.bundled()
        let designed = content.originals.filter { !$0.files.isEmpty }
        #expect(!designed.isEmpty)
        let provider = OriginalsProvider(content: content)
        #expect(provider.capabilities.contains(.download))
        for item in designed {
            #expect(item.access == .download, "\(item.id)")
            #expect(item.license.id == "CC-BY-NC-SA-4.0", "\(item.id)")
            #expect(!item.images.isEmpty, "\(item.id)")
            for file in item.files {
                #expect(file.url.host() == "raw.githubusercontent.com" && file.url.path().hasPrefix("/h3ckman/forge/"), "\(item.id)")
                let target = try await provider.download(file, of: item)
                #expect(target.url == file.url)
            }
        }
    }

    @Test func inchFilesSayTheirUnits() throws {
        let wheel = try #require(try CatalogContent.bundled().featured.items.first { $0.id.key == "nasa-mars-2020-wheel" })
        #expect(wheel.files.first?.units == .inches)
        #expect(LengthUnit.inches.millimeters == 25.4)
    }
}

@Suite("Shapes")
struct ShapeTests {
    func recipe(_ kind: ShapeRecipe.Kind, _ params: [(String, Double)], rules: [ShapeRecipe.Rule] = []) -> ShapeRecipe {
        ShapeRecipe(kind: kind, parameters: params.map { .init(name: $0.0, title: $0.0, defaultValue: $0.1, min: 0, max: 500) }, rules: rules)
    }

    @Test func boxVolumeAndSize() {
        let r = recipe(.box, [("width", 20), ("depth", 10), ("height", 5)])
        let mesh = r.mesh(r.defaults)
        #expect(mesh.isWatertight)
        #expect(abs(mesh.volume - 1000) < 1e-6)
        #expect(r.dimensions(r.defaults) == Dimensions(x: 20, y: 10, z: 5))
        let xs = mesh.positions.map(\.x)
        #expect(abs(xs.max()! - 10) < 1e-9 && abs(xs.min()! + 10) < 1e-9)
        #expect(mesh.positions.map(\.z).min() == 0)
    }

    @Test func roundShapesApproachTheirVolume() {
        let cylinder = recipe(.cylinder, [("diameter", 20), ("height", 10)])
        #expect(abs(cylinder.mesh(cylinder.defaults, segments: 256).volume - .pi * 100 * 10) / (.pi * 1000) < 0.001)
        let tube = recipe(.tube, [("outer_diameter", 20), ("inner_diameter", 10), ("height", 10)])
        let tubeMesh = tube.mesh(tube.defaults, segments: 256)
        #expect(tubeMesh.isWatertight)
        #expect(abs(tubeMesh.volume - .pi * (100 - 25) * 10) / (.pi * 750) < 0.001)
        let cone = recipe(.cone, [("bottom_diameter", 20), ("top_diameter", 0), ("height", 30)])
        #expect(abs(cone.mesh(cone.defaults, segments: 256).volume - .pi * 100 * 30 / 3) / (.pi * 1000) < 0.001)
        let frustum = recipe(.cone, [("bottom_diameter", 20), ("top_diameter", 10), ("height", 30)])
        #expect(frustum.mesh(frustum.defaults).isWatertight)
    }

    @Test func pyramidAndHex() {
        let pyramid = recipe(.pyramid, [("base", 30), ("height", 30)])
        #expect(abs(pyramid.mesh(pyramid.defaults).volume - 30 * 30 * 30 / 3) < 1e-6)
        let hex = recipe(.hexPrism, [("across_flats", 10), ("height", 10)])
        let area = 3.0.squareRoot() / 2 * 100
        #expect(abs(hex.mesh(hex.defaults).volume - area * 10) < 1e-6)
        #expect(abs(hex.dimensions(hex.defaults).y - 10) < 1e-9)
    }

    @Test func stlHasEveryFace() {
        let r = recipe(.box, [("width", 20), ("depth", 10), ("height", 5)])
        let mesh = r.mesh(r.defaults)
        let stl = mesh.stl()
        #expect(stl.count == 84 + mesh.faces.count * 50)
        #expect(stl[80..<84].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) } == UInt32(mesh.faces.count))
    }

    @Test func valuesAreClampedAndRulesChecked() {
        let rule = ShapeRecipe.Rule(less: "inner_diameter", than: "outer_diameter", by: 1, message: "too thin")
        var r = recipe(.tube, [("outer_diameter", 10), ("inner_diameter", 5), ("height", 5)], rules: [rule])
        r.parameters[0].max = 50
        #expect(r.resolved(["outer_diameter": 900])["outer_diameter"] == 50)
        #expect(r.problems(["inner_diameter": 9.5]) == ["too thin"])
        #expect(r.problems([:]).isEmpty)
    }
}

@Suite("Licences")
struct LicenseTests {
    @Test(arguments: [
        ("Creative Commons - Attribution", "CC-BY-4.0"),
        ("Creative Commons - Attribution - Non-Commercial", "CC-BY-NC-4.0"),
        ("Creative Commons - Attribution - Share Alike", "CC-BY-SA-4.0"),
        ("Creative Commons - Attribution - Non-Commercial - No Derivatives", "CC-BY-NC-ND-4.0"),
        ("cc-by-nc-sa 3.0", "CC-BY-NC-SA-3.0"),
        ("CC0", "CC0-1.0"),
        ("Public Domain", "public-domain"),
        ("GNU - GPL", "GPL-3.0"),
        ("BSD License", "BSD"),
        ("Standard Digital File License", "unknown"),
    ])
    func normalizesSiteStrings(text: String, id: String) {
        #expect(CatalogLicense.normalized(text).id == id)
    }

    @Test func siteLicencesStayTheirOwnAndGrantOnlyWhatTheySay() {
        let mmf = CatalogLicense.normalized("LicenseRef-MyMiniFactory")
        #expect(mmf.id == "LicenseRef-MyMiniFactory" && mmf.isKnown && mmf.isSiteLicence)
        #expect(!mmf.allowsCommercialUse && !mmf.allowsDerivatives, "a site licence's id grants nothing by itself")
        let rights = CatalogLicense(id: "LicenseRef-MyMiniFactory", name: "MyMiniFactory licence", terms: "Download - Remix", derivatives: true)
        #expect(rights.allowsDerivatives && !rights.allowsCommercialUse)
        #expect(CatalogLicense.normalized("Download - Share - Maintain License - Credit - Remix - Commercial").id == "unknown",
                "the provider, not normalized, turns MyMiniFactory's rights list into its licence")
    }

    @Test func permissions() {
        let ncnd = CatalogLicense(id: "CC-BY-NC-ND-4.0", name: "")
        #expect(!ncnd.allowsCommercialUse && !ncnd.allowsDerivatives && ncnd.requiresAttribution)
        let sa = CatalogLicense(id: "CC-BY-SA-4.0", name: "")
        #expect(sa.allowsCommercialUse && sa.allowsDerivatives && sa.isShareAlike)
        let pd = CatalogLicense(id: "public-domain", name: "")
        #expect(pd.isPublicDomain && pd.allowsCommercialUse && !pd.requiresAttribution)
        #expect(!CatalogLicense.unknown.allowsCommercialUse && !CatalogLicense.unknown.allowsDerivatives)
    }
}

@Suite("Fit")
struct FitTests {
    @Test func fitsTurnsOrDoesNot() {
        let bed = Dimensions(x: 220, y: 200, z: 250)
        #expect(Dimensions(x: 100, y: 100, z: 100).fit(in: bed) == .fits)
        #expect(Dimensions(x: 190, y: 215, z: 100).fit(in: bed) == .fitsTurned)
        #expect(Dimensions(x: 230, y: 100, z: 100).fit(in: bed) == .tooBig)
        #expect(Dimensions(x: 10, y: 10, z: 260).fit(in: bed) == .tooBig)
    }
}

/// A site-like provider with paging, a delay and failures, standing in for the external ones.
struct FakeSite: CatalogProvider {
    var id: CatalogSourceID = "site"
    var items: [CatalogItem]
    var delay: Duration = .zero
    var failure: CatalogError?
    var source: CatalogSource { CatalogSource(id: id, name: id.rawValue, kind: .site) }
    var capabilities: CatalogCapabilities { [.search, .browse, .paging, .network, .linkOnly] }

    func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        if delay > .zero { try await Task.sleep(for: delay) }
        if let failure { throw failure }
        return LocalSearch.page(items, query: query, after: cursor)
    }

    func item(_ key: String) async throws -> CatalogItem {
        guard let item = items.first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}

func makeItem(_ source: CatalogSourceID, _ key: String, _ title: String, tags: [String] = [], page: String? = nil) -> CatalogItem {
    CatalogItem(id: .init(source: source, key: key), title: title, license: .init(id: "CC-BY-4.0", name: "CC BY 4.0"),
                pageURL: page.flatMap(URL.init(string:)), tags: tags, categories: ["parts"])
}

@Suite("Search")
struct SearchTests {
    @Test func localSearchRanksTitlesFirstAndPages() {
        let items = [makeItem("a", "1", "Desk organizer", tags: ["hook"]), makeItem("a", "2", "Wall hook"), makeItem("a", "3", "Hook rack")]
        let page = LocalSearch.page(items, query: CatalogQuery(text: "hook", pageSize: 2), after: nil)
        #expect(page.items.map(\.id.key) == ["2", "3"])
        #expect(page.total == 3)
        let next = LocalSearch.page(items, query: CatalogQuery(text: "hook", pageSize: 2), after: page.next)
        #expect(next.items.map(\.id.key) == ["1"])
        #expect(next.next == nil)
        #expect(LocalSearch.page(items, query: CatalogQuery(text: "hook zebra"), after: nil).items.isEmpty)
    }

    @Test func federatesWithAttributionAndSurvivesFailures() async throws {
        let content = try CatalogContent.bundled()
        let search = FederatedSearch(providers: [
            FeaturedProvider(content: content),
            OriginalsProvider(content: content),
            FakeSite(id: "slow", items: [makeItem("slow", "x", "Calibration cube remix")], delay: .seconds(5)),
            FakeSite(id: "broken", items: [], failure: .rateLimited(retryAfter: 30)),
            FakeSite(id: "site", items: [makeItem("site", "y", "Cube stand")]),
        ], timeout: .milliseconds(300))
        let results = await search.search(CatalogQuery(text: "cube"))
        let ids = results.groups.map(\.id.rawValue)
        #expect(ids == ["featured", "originals", "slow", "broken", "site"])
        #expect(results.groups.first { $0.id == "slow" }?.error == .timedOut)
        #expect(results.groups.first { $0.id == "broken" }?.error == .rateLimited(retryAfter: 30))
        #expect(results.groups.first { $0.id == "originals" }?.items.first?.id.key == "calibration-cube")
        #expect(results.merged.map(\.id.source.rawValue).prefix(3) == ["featured", "originals", "site"])
    }

    @Test func mergeTakesTurnsAndDropsDuplicatePages() {
        let a = FederatedSearch.Group(source: .init(id: "a", name: "A", kind: .site), items: [makeItem("a", "1", "One", page: "https://x/1"), makeItem("a", "2", "Two")])
        let b = FederatedSearch.Group(source: .init(id: "b", name: "B", kind: .site), items: [makeItem("b", "1", "One again", page: "https://x/1"), makeItem("b", "3", "Three")])
        let merged = FederatedSearch.Results(groups: [a, b]).merged
        #expect(merged.map(\.id.description) == ["a:1", "a:2", "b:3"])
    }

    @Test func contentFilterLeavesOutBlockedItems() async {
        let filter = CatalogContentFilter(blockedTerms: ["Gun"])
        var flagged = makeItem("s", "2", "Figure")
        flagged.flags = [.adult]
        let site = FakeSite(items: [makeItem("s", "1", "Toy gun holder"), flagged, makeItem("s", "3", "Figure stand")])
        let results = await FederatedSearch(providers: [site], filter: filter).search(CatalogQuery())
        #expect(results.merged.map(\.id.key) == ["3"])
    }

    struct SignedOutSite: CatalogProvider {
        var source: CatalogSource { .init(id: "mmf", name: "MyMiniFactory", kind: .site) }
        var capabilities: CatalogCapabilities { [.search, .needsSignIn] }
        var status: CatalogProviderStatus { get async { .needsSignIn } }
        func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage { Issue.record("asked while signed out"); return CatalogPage(items: []) }
        func item(_ key: String) async throws -> CatalogItem { throw CatalogError.notFound }
    }

    @Test func signedOutSourcesSaySoWithoutBeingAsked() async {
        let results = await FederatedSearch(providers: [SignedOutSite()]).search(CatalogQuery(text: "dragon"))
        #expect(results.groups.first?.error == .needsSignIn)
    }

    @Test func paidItemsAreLinksAndSiteLicenceFlagsWin() {
        var paid = makeItem("s", "1", "Dragon")
        paid.files = [CatalogFile(name: "d", url: URL(string: "https://example.com/d.stl")!)]
        #expect(paid.access == .download)
        paid.flags = [.paid]
        #expect(paid.access == .link)
        let site = CatalogLicense(id: "unknown", name: "Site licence", commercial: true, derivatives: false)
        #expect(site.allowsCommercialUse && !site.allowsDerivatives)
    }

    @Test func moreFetchesTheNextPage() async throws {
        let site = FakeSite(items: (0..<5).map { makeItem("site", "\($0)", "Part \($0)") })
        let search = FederatedSearch(providers: [site])
        let first = await search.search(CatalogQuery(pageSize: 2))
        let cursor = try #require(first.groups.first?.next)
        let second = await search.more(from: "site", query: CatalogQuery(pageSize: 2), after: cursor)
        #expect(second?.items.map(\.id.key) == ["2", "3"])
    }
}

@Suite("Catalog")
struct CatalogTests {
    @Test func homeJoinsSourcesInOrder() async throws {
        let content = try CatalogContent.bundled()
        let saved = SavedItems(file: nil)
        try await saved.save(content.originals[0])
        let catalog = Catalog(providers: [FeaturedProvider(content: content), OriginalsProvider(content: content), SavedProvider(store: saved)])
        let (home, failures) = await catalog.home()
        #expect(failures.isEmpty)
        #expect(!home.stories.isEmpty)
        #expect(home.sections.map(\.source) == [.featured, .featured, .originals, .saved])
        let categories = await catalog.categories()
        #expect(categories.first { $0.category.id == "calibration" }?.sources == [.originals])
        #expect(categories.first { $0.category.id == "learning" }?.sources.first == .featured)  // Originals may share it
        let wheel = try await catalog.item(.init(source: .featured, key: "nasa-mars-2020-wheel"))
        #expect(wheel.title == "Mars 2020 rover wheel")
    }

    @Test func seeAllListsTheSectionsItems() async throws {
        let featured = FeaturedProvider(content: try CatalogContent.bundled())
        let kits = try #require(try await featured.home().sections.first { $0.id == "featured.kits" })
        let page = try await featured.items(matching: try #require(kits.seeAll), after: nil)
        #expect(page.items.map(\.id) == kits.items.map(\.id))
    }
}

@Suite("Saved and cache")
struct StorageTests {
    @Test func savedPersistsNewestFirst() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("catalogkit-\(UUID().uuidString)/saved.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let store = SavedItems(file: file)
        try await store.save(makeItem("a", "1", "First"), at: Date(timeIntervalSince1970: 1))
        try await store.save(makeItem("a", "2", "Second"), at: Date(timeIntervalSince1970: 2))
        let reopened = SavedItems(file: file)
        #expect(await reopened.items.map(\.title) == ["Second", "First"])
        try await reopened.remove(.init(source: "a", key: "2"))
        #expect(await reopened.contains(.init(source: "a", key: "1")))
        #expect(await !reopened.contains(.init(source: "a", key: "2")))
        let provider = SavedProvider(store: reopened)
        #expect(try await provider.item("a:1").title == "First")
    }

    final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        func increment() { lock.withLock { value += 1 } }
        var count: Int { lock.withLock { value } }
    }

    struct CountingSite: CatalogProvider {
        let counter: Counter
        var source: CatalogSource { .init(id: "site", name: "Site", kind: .site) }
        var capabilities: CatalogCapabilities { [.search, .download] }
        func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
            counter.increment()
            return CatalogPage(items: [makeItem("site", "1", "One")])
        }
        func item(_ key: String) async throws -> CatalogItem { makeItem("site", key, "One") }
        func download(_ file: CatalogFile, of item: CatalogItem) async throws -> CatalogDownload {
            counter.increment()
            return CatalogDownload(url: file.url, headers: ["Authorization": "Bearer x"])
        }
    }

    @Test func cacheKeepsMetadataForItsAgeAndNeverDownloads() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("catalogkit-cache-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        final class Clock: @unchecked Sendable { var now = Date(timeIntervalSince1970: 0) }
        let clock = Clock()
        let counter = Counter()
        let cache = CatalogCache(directory: directory, now: { clock.now })
        let provider = CachingProvider(CountingSite(counter: counter), cache: cache, maxAge: .seconds(60))
        _ = try await provider.items(matching: CatalogQuery(text: "one"), after: nil)
        _ = try await provider.items(matching: CatalogQuery(text: "one"), after: nil)
        #expect(counter.count == 1)
        // A fresh cache over the same folder reads what the first wrote.
        let reread = CachingProvider(CountingSite(counter: counter), cache: CatalogCache(directory: directory, now: { clock.now }), maxAge: .seconds(60))
        _ = try await reread.items(matching: CatalogQuery(text: "one"), after: nil)
        #expect(counter.count == 1)
        clock.now = Date(timeIntervalSince1970: 120)
        _ = try await provider.items(matching: CatalogQuery(text: "one"), after: nil)
        #expect(counter.count == 2)
        let file = CatalogFile(name: "a", url: URL(string: "https://example.com/a.stl")!)
        _ = try await provider.download(file, of: makeItem("site", "1", "One"))
        _ = try await provider.download(file, of: makeItem("site", "1", "One"))
        #expect(counter.count == 4)
    }
}

@Suite("Lofted shapes") struct LoftTests {
    /// A cup: outside up, inside down. One closed shell with the cup's own volume.
    @Test func aCupIsOneClosedShell() {
        let (ro, ri, h, base) = (22.0, 20.0, 40.0, 2.0)
        let n = 128
        let cup = ShapeMesh.loft(start: [0, 0, 0], rings: [
            ShapeMesh.circle(radius: ro, z: 0, sides: n), ShapeMesh.circle(radius: ro, z: h, sides: n),
            ShapeMesh.circle(radius: ri, z: h, sides: n), ShapeMesh.circle(radius: ri, z: base, sides: n),
        ], end: [0, 0, base])
        #expect(cup.isWatertight)
        let expected = Double.pi * (ro * ro * h - ri * ri * (h - base))
        #expect(abs(cup.volume - expected) / expected < 0.01)
    }

    /// A lid with a lip on top: the plate, then a step in and up.
    @Test func aRectangularLidIsOneClosedShell() {
        let lid = ShapeMesh.loft(start: [0, 0, 0], rings: [
            ShapeMesh.rectangle(width: 60, depth: 40, z: 0), ShapeMesh.rectangle(width: 60, depth: 40, z: 2),
            ShapeMesh.rectangle(width: 55, depth: 35, z: 2), ShapeMesh.rectangle(width: 55, depth: 35, z: 6),
            ShapeMesh.rectangle(width: 52, depth: 32, z: 6), ShapeMesh.rectangle(width: 52, depth: 32, z: 2),
        ], end: [0, 0, 2])
        #expect(lid.isWatertight)
        let expected = 60.0 * 40 * 2 + (55.0 * 35 - 52.0 * 32) * 4
        #expect(abs(lid.volume - expected) < 1e-6)
    }

    @Test func mergedBodiesKeepTheirVolumes() {
        let a = ShapeMesh.prism(sides: 4, bottomRadius: 10, topRadius: nil, height: 5)
        let both = ShapeMesh.merged([a, a.translated([50, 0, 0])])
        #expect(both.isWatertight)
        #expect(abs(both.volume - 2 * a.volume) < 1e-6)
    }
}
