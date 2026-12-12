// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import CatalogKit
import CatalogKitApple

/// Answers requests from small hand-written fixtures shaped like the sites' live answers
/// (forge `docs/research/catalogue-apis.md`).
final class RecordedHTTP: CatalogHTTP, @unchecked Sendable {
    struct Route {
        var path: String
        var status: Int
        var fixture: String?
    }

    private let lock = NSLock()
    private var routes: [Route]
    private var _requests: [URLRequest] = []

    init(_ routes: [Route]) { self.routes = routes }

    var requests: [URLRequest] { lock.withLock { _requests } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url!.path
        let route: Route? = lock.withLock {
            _requests.append(request)
            return routes.first { path == $0.path || path == $0.path + "/" }
        }
        guard let route else { throw URLError(.unsupportedURL) }
        var data = Data()
        if let fixture = route.fixture {
            guard let url = Bundle.module.url(forResource: fixture, withExtension: "json", subdirectory: "Fixtures") else { throw URLError(.fileDoesNotExist) }
            data = try Data(contentsOf: url)
        }
        let headers = route.status == 429 ? ["Retry-After": "30"] : [:]
        return (data, HTTPURLResponse(url: request.url!, statusCode: route.status, httpVersion: nil, headerFields: headers)!)
    }
}

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let device = MyMiniFactoryProvider.Device(deviceID: "device-1", model: "iPhone", locale: "en_US", userAgent: "Thingforge")
private let mmfApp = SiteApp(clientID: "mmf-client", clientKey: "mmf-key", redirect: CatalogSiteConfig.redirect(MyMiniFactoryProvider.id))
private let tvApp = SiteApp(clientID: "tv-client", redirect: CatalogSiteConfig.redirect(ThingiverseProvider.id))
private func valid(_ token: String) -> SiteToken { SiteToken(accessToken: token, expires: now.addingTimeInterval(3600)) }

private func query(_ request: URLRequest) -> [String: String] {
    let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
    return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
}

private func form(_ request: URLRequest) -> [String: String] {
    var parsed = URLComponents()
    parsed.percentEncodedQuery = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    return Dictionary((parsed.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
}

@Suite("MyMiniFactory")
struct MyMiniFactoryTests {
    @Test func searchMapsItemsLicencesAndPages() async throws {
        let http = RecordedHTTP([.init(path: "/api/v2/search", status: 200, fixture: "mmf-search")])
        let tokens = MemorySiteTokenStore([MyMiniFactoryProvider.id: valid("user-token")])
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: tokens, device: device, http: http, now: { now })

        let page = try await provider.items(matching: CatalogQuery(text: "dragon", sort: .popular, pageSize: 3), after: nil)

        let request = try #require(http.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer user-token")
        #expect(query(request) == ["q": "dragon", "page": "1", "per_page": "3", "sort": "popularity", "order": "desc", "store": "0"])
        #expect(page.total == 41)
        #expect(page.next == CatalogCursor("2"))

        let dragon = page.items[0]
        #expect(dragon.id == .init(source: "myminifactory", key: "1001"))
        #expect(dragon.creator == CatalogCreator(name: "Scan Forge", url: URL(string: "https://www.myminifactory.com/users/scanforge")))
        #expect(dragon.license.id == "CC-BY-SA-4.0")
        #expect(dragon.license.allowsCommercialUse && dragon.license.allowsDerivatives)
        #expect(dragon.images.first?.url.absoluteString == "https://cdn.example/mmf/1001-a.jpg", "the primary image comes first")
        #expect(dragon.summary == "A dragon bust, supportless .")
        #expect(dragon.categories == ["art"])
        #expect(dragon.metrics?.likes == 812)
        #expect(dragon.dimensions == Dimensions(x: 48, y: 46, z: 57))
        let shared = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(dragon)) as? [String: Any])
        #expect(shared["size"] as? [String: Double] == ["x": 48, "y": 46, "z": 57], "the size is the shared format's size")
        #expect(dragon.pageURL?.host == "www.myminifactory.com")

        let clip = page.items[1]
        #expect(clip.id.key == "1002")
        #expect(clip.license.name == "MyMiniFactory licence")
        #expect(clip.license.terms == "Download - Share - Maintain License - Credit - Remix - Noncommercial")
        #expect(!clip.license.allowsCommercialUse && !clip.license.allowsDerivatives, "the site's flags decide")
        #expect(clip.creator?.name == "tidydesk")
        #expect(clip.tags == ["cable"])
        #expect(clip.categories == ["household"])

        let knight = page.items[2]
        #expect(knight.flags.contains(.paid))
        #expect(knight.access == .link)
        #expect(knight.categories == ["toys-and-games"])
    }

    @Test func ownLicenceWithoutFlagsReadsItsRightsList() throws {
        let json = #"{"id": 7, "name": "Clip", "license": "Download - Share - Maintain License - Credit - Remix - Commercial"}"#
        let item = try JSONDecoder().decode(MMF.Object.self, from: Data(json.utf8)).item
        #expect(item.license.id == "LicenseRef-MyMiniFactory")
        #expect(item.license.terms == "Download - Share - Maintain License - Credit - Remix - Commercial")
        #expect(item.license.allowsCommercialUse && item.license.allowsDerivatives)
        let shared = try JSONDecoder().decode(CatalogItem.self, from: JSONEncoder().encode(item))
        #expect(shared.license == item.license, "the licence survives the shared format")
    }

    @Test func featuredCollectionAndNextPage() async throws {
        let http = RecordedHTTP([.init(path: "/api/v2/search", status: 200, fixture: "mmf-search")])
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: MemorySiteTokenStore([MyMiniFactoryProvider.id: valid("t")]), device: device, http: http, now: { now })
        _ = try await provider.items(matching: CatalogQuery(collection: "featured", sort: .newest, pageSize: 20), after: CatalogCursor("3"))
        let sent = query(try #require(http.requests.first))
        #expect(sent["featured"] == "1")
        #expect(sent["page"] == "3")
        #expect(sent["sort"] == "date")
    }

    @Test func itemKeepsPrintableFilesAndPlainText() async throws {
        let http = RecordedHTTP([.init(path: "/api/v2/objects/1001", status: 200, fixture: "mmf-object")])
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: MemorySiteTokenStore([MyMiniFactoryProvider.id: valid("t")]), device: device, http: http, now: { now })

        let item = try await provider.item("1001")
        #expect(item.metrics == CatalogMetrics(likes: 812, makes: 2, views: 9100))
        #expect(item.creator?.image?.absoluteString == "https://cdn.example/mmf/scanforge-thumb.jpg", "the small avatar first")
        #expect(item.flags.contains(.presupported), "from the pre-supported tag")
        #expect(item.flags.contains(.staffPick))
        #expect(item.instructions == "Layer 0.12 mm.\nNo supports needed.", "line breaks kept, markup gone")
        #expect(item.files.first?.thumbnail?.absoluteString == "https://cdn.example/mmf/dragon_bust.png")
        #expect(item.files.map(\.name) == ["dragon_bust.STL", "base.3mf"])
        #expect(item.files.map(\.format) == ["stl", "3mf"])
        #expect(item.files.first?.bytes == 2_345_678)
        #expect(item.access == .download)
        #expect(item.summary == "A dragon bust, supportless . Prints at 0.12&0.16 mm.")
        #expect(item.categories == ["art", "toys-and-games"])
        #expect(item.published == SiteRequest.date("2025-03-04T10:20:30+00:00"))

        let download = try await provider.download(item.files[0], of: item)
        #expect(download.url == item.files[0].url)
        #expect(download.headers == ["Authorization": "Bearer t"])
    }

    @Test func signInIsImplicitThenMobileLogin() async throws {
        let http = RecordedHTTP([.init(path: "/v1/oauth/mobile/login", status: 200, fixture: "mmf-token")])
        let tokens = MemorySiteTokenStore()
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: tokens, device: device, http: http, now: { now })
        #expect(await provider.status == .needsSignIn)

        let page = provider.signIn.url(state: "abc")
        let sent = Dictionary((URLComponents(url: page, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        #expect(page.host == "auth.myminifactory.com")
        #expect(sent == ["client_id": "mmf-client", "redirect_uri": "app.thingforge://oauth/myminifactory", "response_type": "token", "state": "abc"])

        let callback = URL(string: "app.thingforge://oauth/myminifactory#access_token=short&expires_in=600&state=abc&token_type=Bearer")!
        try await provider.completeSignIn(callback: callback, state: "abc")

        let login = try #require(http.requests.first)
        #expect(login.httpMethod == "POST")
        let body = form(login)
        #expect(body["client_key"] == "mmf-key")
        #expect(body["access_token"] == "short")
        #expect(body["device_info"]?.contains("\"device_id\":\"device-1\"") == true)
        #expect(await tokens.token(for: MyMiniFactoryProvider.id) == SiteToken(accessToken: "mmf-long-token", expires: now.addingTimeInterval(7200)))
        #expect(await provider.status == .ready)
    }

    @Test func signInWithoutAClientKeyKeepsTheShortToken() async throws {
        let app = SiteApp(clientID: "mmf-client", redirect: mmfApp.redirect)
        let tokens = MemorySiteTokenStore()
        let provider = MyMiniFactoryProvider(app: app, tokens: tokens, device: device, http: RecordedHTTP([]), now: { now })
        try await provider.completeSignIn(callback: URL(string: "app.thingforge://oauth/myminifactory#access_token=short&expires_in=600&state=s")!, state: "s")
        #expect(await tokens.token(for: MyMiniFactoryProvider.id)?.accessToken == "short")
    }

    /// MyMiniFactory answers `null` when it won't give this app the 2-hour mobile login for apps it hasn't enabled.
    @Test func aRefusedMobileLoginKeepsTheShortToken() async throws {
        let http = RecordedHTTP([.init(path: "/v1/oauth/mobile/login", status: 200, fixture: "mmf-null")])
        let tokens = MemorySiteTokenStore()
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: tokens, device: device, http: http, now: { now })
        try await provider.completeSignIn(callback: URL(string: "app.thingforge://oauth/myminifactory#access_token=short&expires_in=600&state=s")!, state: "s")
        #expect(http.requests.count == 1)
        #expect(await tokens.token(for: MyMiniFactoryProvider.id) == SiteToken(accessToken: "short", expires: now.addingTimeInterval(600)))
        #expect(throws: SiteSignInError.refused("no token")) { try SiteRequest.oauthToken(Data("null".utf8), now: now) }
        #expect(throws: SiteSignInError.refused("invalid client")) { try SiteRequest.oauthToken(Data(#"{"error":"invalid client"}"#.utf8), now: now) }
        #expect(try SiteRequest.oauthToken(Data(#""bare""#.utf8), now: now).accessToken == "bare")
    }

    @Test(arguments: [
        ("70x70x150", Dimensions(x: 70, y: 70, z: 150)),
        ("63 68 63", Dimensions(x: 63, y: 68, z: 63)),
        ("48 x 46 x 57 mm", Dimensions(x: 48, y: 46, z: 57)),
        ("6,5 x 2 x 1 cm", Dimensions(x: 65, y: 20, z: 10)),
        ("2 x 1 x 1 in", Dimensions(x: 50.8, y: 25.4, z: 25.4)),
    ])
    func sizesPeopleWrite(text: String, size: Dimensions) {
        #expect(SiteRequest.dimensions(text) == size)
    }

    @Test func sizesThatArentThreeNumbersAreIgnored() {
        #expect(SiteRequest.dimensions("about 10 cm tall") == nil)
        #expect(SiteRequest.dimensions("") == nil)
        #expect(SiteRequest.dimensions("0 x 10 x 10") == nil)
    }

    @Test func presupportedFromTitlesAndTags() {
        #expect(SiteRequest.isPresupported(title: "Dwarf ranger (Presupported)", tags: []))
        #expect(SiteRequest.isPresupported(title: "Knight", tags: ["32mm", "pre-supported"]))
        #expect(!SiteRequest.isPresupported(title: "Bracket", tags: ["supports needed"]))
    }

    @Test func callbacksFromAnotherAttemptOrARefusalFail() async throws {
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: MemorySiteTokenStore(), device: device, http: RecordedHTTP([]), now: { now })
        await #expect(throws: SiteSignInError.stateMismatch) {
            try await provider.completeSignIn(callback: URL(string: "app.thingforge://oauth/myminifactory#access_token=x&state=other")!, state: "mine")
        }
        await #expect(throws: SiteSignInError.refused("access_denied")) {
            try await provider.completeSignIn(callback: URL(string: "app.thingforge://oauth/myminifactory?error=access_denied&state=mine")!, state: "mine")
        }
    }

    @Test func anExpiredTokenIsRefreshedWithTheDevice() async throws {
        let http = RecordedHTTP([
            .init(path: "/v1/oauth/mobile/refresh", status: 200, fixture: "mmf-token"),
            .init(path: "/api/v2/search", status: 200, fixture: "mmf-search"),
        ])
        let tokens = MemorySiteTokenStore([MyMiniFactoryProvider.id: SiteToken(accessToken: "old", expires: now.addingTimeInterval(-10))])
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: tokens, device: device, http: http, now: { now })
        #expect(await provider.status == .ready)

        _ = try await provider.items(matching: CatalogQuery(text: "x"), after: nil)
        let refresh = form(http.requests[0])
        #expect(refresh == ["client_key": "mmf-key", "access_token": "old", "device_id": "device-1"])
        #expect(http.requests[1].value(forHTTPHeaderField: "Authorization") == "Bearer mmf-long-token")
    }

    @Test func aRejectedTokenAsksForSignInAgain() async throws {
        let http = RecordedHTTP([.init(path: "/api/v2/search", status: 401, fixture: nil)])
        let tokens = MemorySiteTokenStore([MyMiniFactoryProvider.id: valid("revoked")])
        let provider = MyMiniFactoryProvider(app: mmfApp, tokens: tokens, device: device, http: http, now: { now })
        await #expect(throws: CatalogError.needsSignIn) { try await provider.items(matching: CatalogQuery(text: "x"), after: nil) }
        #expect(await tokens.token(for: MyMiniFactoryProvider.id) == nil)
        #expect(await provider.status == .needsSignIn)
    }
}

@Suite("Thingiverse")
struct ThingiverseTests {
    @Test func searchMapsHitsAndFlagsAdultItems() async throws {
        let http = RecordedHTTP([.init(path: "/search/benchy boat", status: 200, fixture: "tv-search")])
        let provider = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore([ThingiverseProvider.id: valid("tv")]), http: http, now: { now })

        let page = try await provider.items(matching: CatalogQuery(text: "benchy boat", sort: .newest, pageSize: 4), after: nil)
        let request = try #require(http.requests.first)
        #expect(request.url?.absoluteString.hasPrefix("https://api.thingiverse.com/search/benchy%20boat/?") == true)
        #expect(query(request) == ["type": "things", "sort": "newest", "page": "1", "per_page": "4"])
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tv")
        #expect(page.total == 75)
        #expect(page.next == CatalogCursor("2"))

        let benchy = page.items[0]
        #expect(benchy.id == .init(source: "thingiverse", key: "2001"))
        #expect(benchy.creator?.name == "boatfan")
        #expect(benchy.images.first == CatalogImage(url: URL(string: "https://cdn.example/tv/2001.jpg")!, thumbnail: URL(string: "https://cdn.example/tv/2001-thumb.jpg")))
        #expect(benchy.metrics == CatalogMetrics(likes: 120, makes: 14, collects: 30))
        #expect(!benchy.license.isKnown, "search results carry no licence; the model page fetches it")
        #expect(page.items[1].flags.contains(.adult))
    }

    @Test func emptyTextListsFeaturedOrPopular() async throws {
        let http = RecordedHTTP([
            .init(path: "/featured", status: 200, fixture: "tv-featured"),
            .init(path: "/popular", status: 200, fixture: "tv-featured"),
        ])
        let provider = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore([ThingiverseProvider.id: valid("tv")]), http: http, now: { now })
        let home = try await provider.home()
        #expect(home.sections.map(\.title) == ["Featured on Thingiverse", "Popular on Thingiverse"])
        #expect(home.sections[0].items.map(\.title) == ["Wall hook", "Spool holder"])
        #expect(Set(http.requests.map { $0.url!.path }) == ["/featured", "/popular"])
    }

    @Test func itemAddsLicenceFilesAndRemixFlag() async throws {
        let http = RecordedHTTP([
            .init(path: "/things/2001", status: 200, fixture: "tv-thing"),
            .init(path: "/things/2001/files", status: 200, fixture: "tv-files"),
        ])
        let provider = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore([ThingiverseProvider.id: valid("tv")]), http: http, now: { now })

        let item = try await provider.item("2001")
        #expect(item.license.id == "CC-BY-NC-4.0")
        #expect(!item.license.allowsCommercialUse)
        #expect(!item.license.allowsDerivatives, "allows_derivatives: false wins")
        #expect(item.flags == [.remix, .aiGenerated, .staffPick])
        #expect(item.creator?.image?.absoluteString == "https://cdn.example/tv/boatfan-thumb.jpg")
        #expect(item.metrics == CatalogMetrics(likes: 120, downloads: 4500, makes: 14, views: 9800, comments: 6, remixes: 3, collects: 30))
        #expect(item.flags.isSuperset(of: [.aiGenerated, .staffPick]))
        #expect(item.instructions == "Print at 0.2 mm.\nNo supports.")
        #expect(item.links == [CatalogLink(title: "Speed guide.pdf", url: URL(string: "https://cdn.example/tv/assets/speed_guide.pdf")!)],
                "only documents from the download's file list")
        let stl = try #require(item.files.first)
        #expect(stl.thumbnail?.absoluteString == "https://cdn.example/tv/benchy_fast.png")
        #expect(stl.modified == SiteRequest.date("2024-05-06 07:05:00"))
        #expect(stl.downloads == 4100)
        #expect(stl.checksum?.description == "md5:b8ae14b628eeadfb8f9b68a7e3028613", "Thingiverse's hash is MD5, lowercased")
        let zip = try #require(item.files.first { $0.isArchive })
        #expect(zip.name == "benchy_parts.zip" && zip.checksum == nil, "a hash that isn't MD5 is dropped, not trusted")
        #expect(item.modified == SiteRequest.date("2024-06-01T10:00:00+00:00"))
        #expect(item.images.first?.url.absoluteString == "https://cdn.example/tv/2001-display-large.jpg")
        #expect(item.images.first?.thumbnail?.absoluteString == "https://cdn.example/tv/2001-thumb-medium.jpg")
        #expect(item.files.map(\.name) == ["benchy_fast.stl", "benchy_parts.zip"], "the readme stays on the page")
        #expect(item.tags == ["benchy", "calibration"])
        #expect(item.categories == ["calibration"])
        #expect(item.metrics?.downloads == 4500)

        let download = try await provider.download(item.files[0], of: item)
        #expect(download.url.absoluteString == "https://api.thingiverse.com/files/9001/download")
        #expect(download.headers["Authorization"] == "Bearer tv")
    }

    @Test func rateLimitsAndRejectedTokensBecomeCatalogErrors() async throws {
        let limited = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore([ThingiverseProvider.id: valid("tv")]),
                                          http: RecordedHTTP([.init(path: "/popular", status: 429, fixture: nil)]), now: { now })
        await #expect(throws: CatalogError.rateLimited(retryAfter: 30)) { try await limited.items(matching: CatalogQuery(sort: .popular), after: nil) }

        let tokens = MemorySiteTokenStore([ThingiverseProvider.id: valid("tv")])
        let rejected = ThingiverseProvider(app: tvApp, tokens: tokens, http: RecordedHTTP([.init(path: "/popular", status: 401, fixture: nil)]), now: { now })
        await #expect(throws: CatalogError.needsSignIn) { try await rejected.items(matching: CatalogQuery(sort: .popular), after: nil) }
        #expect(await tokens.token(for: ThingiverseProvider.id) == nil)

        let broken = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore([ThingiverseProvider.id: valid("tv")]),
                                         http: RecordedHTTP([.init(path: "/popular", status: 503, fixture: nil)]), now: { now })
        await #expect(throws: CatalogError.unavailable("Thingiverse didn't answer (HTTP 503).")) { try await broken.items(matching: CatalogQuery(sort: .popular), after: nil) }
    }

    @Test func signInUsesTheBrokerOnlyWhenOneIsSet() async throws {
        let implicit = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore(), http: RecordedHTTP([]), now: { now })
        #expect(implicit.signIn.url(state: "s").absoluteString.contains("response_type=token"))
        #expect(!implicit.signIn.url(state: "s").absoluteString.contains("secret"))

        let tokens = MemorySiteTokenStore()
        let http = RecordedHTTP([.init(path: "/v1/oauth/thingiverse/token", status: 200, fixture: "mmf-token")])
        var app = tvApp
        app.broker = URL(string: "https://auth.example.test/")
        let brokered = ThingiverseProvider(app: app, tokens: tokens, http: http, now: { now })
        #expect(brokered.signIn.url(state: "s").absoluteString.contains("response_type=code"))

        try await brokered.completeSignIn(callback: URL(string: "app.thingforge://oauth/thingiverse?code=c0de&state=s")!, state: "s")
        let exchange = try #require(http.requests.first)
        #expect(exchange.url?.host == "auth.example.test")
        #expect(form(exchange) == ["code": "c0de", "redirect_uri": "app.thingforge://oauth/thingiverse"])
        #expect(await tokens.token(for: ThingiverseProvider.id)?.accessToken == "mmf-long-token")
    }
}

@Suite("Content policy and federated search across sites")
struct SitesTogetherTests {
    @Test func thePolicyLoadsAndMatchesPhrasesNotParts() throws {
        let filter = try CatalogContentFilter.bundled()
        #expect(filter.blockedFlags == [.adult, .paid])
        func item(_ title: String, tags: [String] = []) -> CatalogItem {
            CatalogItem(id: .init(source: "test", key: title), title: title, license: .unknown, tags: tags)
        }
        #expect(!filter.allows(item("AR-15 Lower Receiver")))
        #expect(!filter.allows(item("Desk organiser", tags: ["Glock"])))
        #expect(!filter.allows(item("80% lower jig")))
        #expect(filter.allows(item("Gundam stand", tags: ["gunpla"])))
        #expect(filter.allows(item("Lower shelf bracket")))
        #expect(filter.allows(item("Pistol shrimp figure")))
        #expect(!filter.allows(CatalogQuery(text: "ghost gun")))
        #expect(filter.allows(CatalogQuery(text: "ghost costume")))
    }

    @Test func blockedItemsAreLeftOut() throws {
        let json = #"{"rules":{"dropSiteFlagged":true,"dropPaid":false},"blockedTerms":{},"blockedItems":[{"source":"thingiverse","key":"2001"}]}"#
        let filter = try CatalogContentFilter.policy(Data(json.utf8))
        #expect(!filter.allows(CatalogItem(id: .init(source: "thingiverse", key: "2001"), title: "Benchy", license: .unknown)))
        #expect(filter.allows(CatalogItem(id: .init(source: "thingiverse", key: "2002"), title: "Benchy", license: .unknown)))

        var hiding = filter
        let byBoatfan = CatalogItem(id: .init(source: "thingiverse", key: "2005"), title: "Tug", creator: CatalogCreator(name: "BoatFan"), license: .unknown)
        hiding.blockedCreators = [try #require(CatalogContentFilter.creatorKey(byBoatfan))]
        #expect(!hiding.allows(byBoatfan))
        let elsewhere = CatalogItem(id: .init(source: "myminifactory", key: "1"), title: "Tug", creator: CatalogCreator(name: "BoatFan"), license: .unknown)
        #expect(hiding.allows(elsewhere), "hiding a creator is per site")
    }

    @Test func oneQueryAsksEverySignedInSiteAndFiltersTheAnswers() async throws {
        let mmf = MyMiniFactoryProvider(app: mmfApp, tokens: MemorySiteTokenStore([MyMiniFactoryProvider.id: valid("m")]), device: device,
                                        http: RecordedHTTP([.init(path: "/api/v2/search", status: 200, fixture: "mmf-search")]), now: { now })
        let tv = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore([ThingiverseProvider.id: valid("t")]),
                                     http: RecordedHTTP([.init(path: "/search/stand", status: 200, fixture: "tv-search")]), now: { now })
        let search = FederatedSearch(providers: [mmf, tv], filter: try CatalogContentFilter.bundled())

        let results = await search.search(CatalogQuery(text: "stand"))
        #expect(results.groups.map(\.id) == ["myminifactory", "thingiverse"])
        #expect(results.groups[0].items.map(\.id.key) == ["1001", "1002"], "the paid miniature stays out")
        #expect(results.groups[1].items.map(\.id.key) == ["2001", "2004"], "the adult item and the gun part stay out")

        let blocked = await search.search(CatalogQuery(text: "auto sear"))
        #expect(blocked.groups.isEmpty)
    }

    @Test func aSignedOutSiteSaysSoWithoutAsking() async throws {
        let http = RecordedHTTP([])
        let tv = ThingiverseProvider(app: tvApp, tokens: MemorySiteTokenStore(), http: http, now: { now })
        let results = await FederatedSearch(providers: [tv]).search(CatalogQuery(text: "benchy"))
        #expect(results.groups.first?.error == .needsSignIn)
        #expect(http.requests.isEmpty)
    }

    @Test func configComesFromTheInfoPlistAndSkipsUnsetSites() {
        let empty = CatalogSiteConfig(info: ["ThingforgeMyMiniFactoryClientID": "$(CATALOG_MMF_CLIENT_ID)", "ThingforgeThingiverseClientID": ""])
        #expect(empty.myMiniFactory == nil && empty.thingiverse == nil)

        let set = CatalogSiteConfig(info: ["ThingforgeMyMiniFactoryClientID": "m", "ThingforgeThingiverseClientID": "t",
                                           "ThingforgeCatalogBroker": "https://auth.example.test"])
        #expect(set.myMiniFactory == SiteApp(clientID: "m", redirect: URL(string: "app.thingforge://oauth/myminifactory")!))
        #expect(set.thingiverse?.broker == URL(string: "https://auth.example.test"))
    }
}
