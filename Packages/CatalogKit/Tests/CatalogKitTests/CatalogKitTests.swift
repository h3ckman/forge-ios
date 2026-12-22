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

    /// Originals with no files are built on the device from their generator: today the seven
    /// simple shapes, each a Basic Shape preset (the app builds them with Sampo3D's core).
    @Test func originalsWithoutFilesAreGeneratorPresets() throws {
        let built = try CatalogContent.bundled().originals.filter { $0.files.isEmpty }
        #expect(built.count == 7)
        for item in built {
            let generator = try #require(item.generator, "\(item.id) has neither files nor a generator")
            #expect(item.access == .build)
            #expect(generator.id == "basic-shape", "\(item.id)")
            #expect(generator.values["shape"] != nil, "\(item.id)")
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
