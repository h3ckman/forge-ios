// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// MyMiniFactory through its API v2 with the person's own sign-in (forge D-59). Sign-in uses
/// the implicit grant, then MyMiniFactory's mobile login for a longer token, so no client secret
/// is involved. Endpoints and fields: forge `docs/research/catalogue-apis.md`.
public struct MyMiniFactoryProvider: SiteCatalogProvider {
    public static let id: CatalogSourceID = "myminifactory"
    public static let api = URL(string: "https://www.myminifactory.com/api/v2/")!
    public static let authService = URL(string: "https://auth.myminifactory.com/")!
    public static let authorizePage = URL(string: "https://auth.myminifactory.com/web/authorize")!

    /// What MyMiniFactory's mobile login asks about the device; the app fills it in.
    public struct Device: Hashable, Sendable, Codable {
        public var deviceID: String
        public var manufacturer: String
        public var model: String
        public var locale: String
        public var userAgent: String

        public init(deviceID: String, manufacturer: String = "Apple", model: String, locale: String, userAgent: String) {
            self.deviceID = deviceID
            self.manufacturer = manufacturer
            self.model = model
            self.locale = locale
            self.userAgent = userAgent
        }
    }

    public let app: SiteApp
    let tokens: any SiteTokenStore
    let http: any CatalogHTTP
    let device: Device
    let now: @Sendable () -> Date

    public init(app: SiteApp, tokens: any SiteTokenStore, device: Device, http: any CatalogHTTP = URLSessionCatalogHTTP(),
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.app = app
        self.tokens = tokens
        self.device = device
        self.http = http
        self.now = now
    }

    /// The site as people see it, whether or not it's set up on this device.
    public static let source = CatalogSource(id: id, name: "MyMiniFactory", kind: .site, homepage: URL(string: "https://www.myminifactory.com"))

    public var source: CatalogSource { Self.source }

    public var capabilities: CatalogCapabilities { [.search, .home, .paging, .network, .download, .needsSignIn] }

    public var status: CatalogProviderStatus {
        get async {
            guard let token = await tokens.token(for: Self.id) else { return .needsSignIn }
            if token.isExpired(at: now()) && app.clientKey == nil { return .needsSignIn }
            return .ready
        }
    }

    // MARK: Sign-in

    /// The sign-in page to open (implicit grant).
    public var signIn: SiteSignIn { SiteSignIn(source: Self.id, authorize: Self.authorizePage, app: SiteApp(clientID: app.clientID, redirect: app.redirect)) }

    /// Finishes sign-in from the callback: keeps the token, trading it for a two-hour one through
    /// the mobile login when Thingforge has a client key.
    public func completeSignIn(callback: URL, state: String) async throws {
        var token = try signIn.token(from: callback, state: state, now: now())
        // The 2-hour mobile login is a bonus: when MyMiniFactory refuses it, the short sign-in token still works.
        if app.clientKey != nil, let longer = try? await mobileLogin(token) { token = longer }
        await tokens.setToken(token, for: Self.id)
    }

    public func signOut() async { await tokens.setToken(nil, for: Self.id) }

    func mobileLogin(_ token: SiteToken) async throws -> SiteToken {
        let info = try JSONEncoder().encode([
            "device_id": device.deviceID, "manufacturer": device.manufacturer, "device_model": device.model,
            "locale": device.locale, "user_agent": device.userAgent,
        ])
        return try await postAuth("v1/oauth/mobile/login", [
            "client_key": app.clientKey ?? "", "access_token": token.accessToken, "device_info": String(decoding: info, as: UTF8.self),
        ])
    }

    func refresh(_ token: SiteToken) async throws -> SiteToken {
        try await postAuth("v1/oauth/mobile/refresh", [
            "client_key": app.clientKey ?? "", "access_token": token.accessToken, "device_id": device.deviceID,
        ])
    }

    private func postAuth(_ path: String, _ form: [String: String]) async throws -> SiteToken {
        var request = URLRequest(url: Self.authService.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = SiteRequest.form(form)
        let (data, response) = try await http.send(request)
        try SiteRequest.check(response, data: data, site: "MyMiniFactory")
        return try SiteRequest.oauthToken(data, now: now())
    }

    /// The person's current token, refreshed when it's run out; none means sign in again.
    func accessToken() async throws -> String {
        guard var token = await tokens.token(for: Self.id) else { throw CatalogError.needsSignIn }
        if token.isExpired(at: now()) {
            guard app.clientKey != nil, let renewed = try? await refresh(token) else {
                await tokens.setToken(nil, for: Self.id)
                throw CatalogError.needsSignIn
            }
            token = renewed
            await tokens.setToken(token, for: Self.id)
        }
        return token.accessToken
    }

    // MARK: Catalogue

    public func home() async throws -> CatalogHome {
        let featured = CatalogQuery(collection: "featured", sort: .popular, pageSize: 12)
        let newest = CatalogQuery(sort: .newest, pageSize: 12)
        async let a = items(matching: featured, after: nil)
        async let b = items(matching: newest, after: nil)
        return CatalogHome(sections: [
            CatalogSection(id: "myminifactory.featured", source: Self.id, title: "Featured on MyMiniFactory", items: try await a.items, seeAll: featured),
            CatalogSection(id: "myminifactory.newest", source: Self.id, title: "New on MyMiniFactory", items: try await b.items, seeAll: newest),
        ])
    }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        let page = cursor.flatMap { Int($0.value) } ?? 1
        var parameters: [String: String] = ["page": String(page), "per_page": String(query.pageSize)]
        // A category reads as words: MyMiniFactory's own category ids aren't mapped yet.
        let text = [query.text, query.category ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
        parameters["q"] = text
        // Free models only: the content policy hides paid ones, and a store-heavy page would come back empty.
        parameters["store"] = "0"
        if query.collection == "featured" { parameters["featured"] = "1" }
        switch query.sort {
        case .newest: parameters["sort"] = "date"; parameters["order"] = "desc"
        case .popular: parameters["sort"] = "popularity"; parameters["order"] = "desc"
        case .relevance, .title: break
        }
        let answer: MMF.Search = try await get("search", parameters)
        let items = answer.items.map(\.item)
        let more = answer.total_count.map { page * query.pageSize < $0 } ?? (items.count == query.pageSize)
        return CatalogPage(items: items, next: more ? CatalogCursor(String(page + 1)) : nil, total: answer.total_count)
    }

    public func item(_ key: String) async throws -> CatalogItem {
        let object: MMF.Object = try await get("objects/\(key)", [:])
        return object.item
    }

    public func download(_ file: CatalogFile, of item: CatalogItem) async throws -> CatalogDownload {
        CatalogDownload(url: file.url, headers: ["Authorization": "Bearer \(try await accessToken())"])
    }

    private func get<T: Decodable>(_ path: String, _ parameters: [String: String]) async throws -> T {
        var components = URLComponents(url: Self.api.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !parameters.isEmpty { components.queryItems = parameters.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(try await accessToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await http.send(request)
        if response.statusCode == 401 { await tokens.setToken(nil, for: Self.id) }
        try SiteRequest.check(response, data: data, site: "MyMiniFactory")
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw CatalogError.unavailable("MyMiniFactory sent something Thingforge couldn't read.") }
    }
}

/// MyMiniFactory's JSON, as its OpenAPI spec describes it. Fields that may be missing are optional.
enum MMF {
    struct Search: Decodable {
        var total_count: Int?
        var items: [Object]
    }

    struct Object: Decodable {
        var id: LooseString
        var url: String?
        var name: String
        var description: String?
        var printing_details: String?
        var featured: Bool?
        var likes: Int?
        var views: Int?
        var published_at: String?
        var designer: User?
        var images: [Image]?
        var files: List<File>?
        var tags: [LooseTag]?
        var categories: List<Category>?
        var license: String?
        var licenses: [LicenseFlag]?
        var price: Price?
        var dimensions: String?
        var remix: Bool?
        /// The makes people posted; only their number is kept.
        var prints: [Ignored]?

        var item: CatalogItem {
            var flags: Set<CatalogItem.Flag> = []
            if let value = price?.amount, value > 0 { flags.insert(.paid) }
            if remix == true { flags.insert(.remix) }
            if featured == true { flags.insert(.staffPick) }
            let tagNames = (tags ?? []).map(\.name)
            if SiteRequest.isPresupported(title: name, tags: tagNames) { flags.insert(.presupported) }
            let allowed = Dictionary((licenses ?? []).map { ($0.type, $0.value) }, uniquingKeysWith: { a, _ in a })
            var licence = CatalogLicense.normalized(license ?? "")
            // MyMiniFactory's own licences read as a list of rights ("Download - Share - Credit - …");
            // name them for the site and keep the list as the terms.
            // The per-object flags below win; without them the list itself says what's granted.
            if !licence.isKnown, let raw = license, raw.contains(" - ") {
                let rights = Set(raw.lowercased().components(separatedBy: " - ").map { $0.trimmingCharacters(in: .whitespaces) })
                licence = CatalogLicense(id: "LicenseRef-MyMiniFactory", name: "MyMiniFactory licence", terms: raw,
                                         commercial: rights.contains("commercial"), derivatives: rights.contains("remix"))
            }
            if let commercial = allowed["commercial-use"] { licence.commercial = commercial }
            if let remix = allowed["remix"] { licence.derivatives = remix }
            let ordered = (images ?? []).sorted { ($0.is_primary ?? false) && !($1.is_primary ?? false) }
            let pictures: [CatalogImage] = ordered.compactMap { image in
                guard let url = image.large?.link ?? image.standard?.link ?? image.original?.link else { return nil }
                return CatalogImage(url: url, thumbnail: image.thumbnail?.link ?? image.standard?.link)
            }
            let downloads: [CatalogFile] = (files?.items ?? []).compactMap { file in
                guard SiteRequest.printable.contains(SiteRequest.fileExtension(file.filename)) else { return nil }
                guard let url = SiteRequest.url(file.download_url) else { return nil }
                return CatalogFile(name: file.filename, url: url, format: SiteRequest.fileExtension(file.filename), bytes: file.size,
                                   thumbnail: SiteRequest.url(file.thumbnail_url))
            }
            return CatalogItem(
                id: .init(source: MyMiniFactoryProvider.id, key: id.value), title: name,
                summary: description.map(Self.plain),
                instructions: printing_details.flatMap(Self.lines), creator: designer?.creator, license: licence,
                images: pictures, files: downloads, pageURL: SiteRequest.url(url), dimensions: SiteRequest.dimensions(dimensions),
                tags: (tags ?? []).map(\.name).filter { !$0.isEmpty },
                categories: SiteCategories.ids(for: (categories?.items ?? []).map(\.name)),
                published: SiteRequest.date(published_at), metrics: CatalogMetrics(likes: likes, makes: prints?.count, views: views),
                flags: flags
            )
        }

        /// Plain text that keeps its line breaks, as step-by-step instructions need; nil when empty.
        static func lines(_ text: String) -> String? {
            let lines = text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false)
                .map { plain(String($0)) }
            let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return joined.isEmpty ? nil : joined
        }

        /// MyMiniFactory's descriptions may be HTML; cards want text.
        static func plain(_ html: String) -> String {
            html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "&nbsp;", with: " ").replacingOccurrences(of: "&amp;", with: "&")
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
    }

    struct User: Decodable {
        var username: String?
        var name: String?
        var profile_url: String?
        var avatar_url: String?
        var avatar_thumbnail_url: String?
        var creator: CatalogCreator? {
            guard let shown = name ?? username else { return nil }
            return CatalogCreator(name: shown, url: SiteRequest.url(profile_url),
                                  image: SiteRequest.url(avatar_thumbnail_url) ?? SiteRequest.url(avatar_url))
        }
    }

    struct Image: Decodable {
        struct Size: Decodable {
            var url: String?
            var link: URL? { SiteRequest.url(url) }
        }
        var is_primary: Bool?
        var original: Size?
        var thumbnail: Size?
        var standard: Size?
        var large: Size?
    }

    struct File: Decodable {
        var filename: String
        var download_url: String?
        var thumbnail_url: String?
        var size: Int?
    }

    struct Category: Decodable { var name: String }
    struct LicenseFlag: Decodable {
        var type: String
        var value: Bool
    }

    struct Price: Decodable {
        var value: LooseString?
        var amount: Double? { value.flatMap { Double($0.value) } }
    }

    /// A list sent as an array or as `{ "items": [...] }`.
    struct List<T: Decodable>: Decodable {
        var items: [T]
        private enum Keys: String, CodingKey { case items }
        init(from decoder: any Decoder) throws {
            if let array = try? decoder.singleValueContainer().decode([T].self) { items = array; return }
            items = try decoder.container(keyedBy: Keys.self).decodeIfPresent([T].self, forKey: .items) ?? []
        }
    }
}
