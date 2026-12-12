// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Thingiverse through its REST API with the person's own sign-in (forge D-59). Sign-in is the
/// implicit grant, or the code grant through a token broker when `SiteApp.broker` is set
/// (Thingiverse's code exchange needs the client secret). Its limit is 300 requests per five
/// minutes per token. Endpoints and fields: forge `docs/research/catalogue-apis.md`.
public struct ThingiverseProvider: SiteCatalogProvider {
    public static let id: CatalogSourceID = "thingiverse"
    public static let api = URL(string: "https://api.thingiverse.com/")!
    public static let authorizePage = URL(string: "https://www.thingiverse.com/login/oauth/authorize")!

    public let app: SiteApp
    let tokens: any SiteTokenStore
    let http: any CatalogHTTP
    let now: @Sendable () -> Date

    public init(app: SiteApp, tokens: any SiteTokenStore, http: any CatalogHTTP = URLSessionCatalogHTTP(),
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.app = app
        self.tokens = tokens
        self.http = http
        self.now = now
    }

    /// The site as people see it, whether or not it's set up on this device.
    public static let source = CatalogSource(id: id, name: "Thingiverse", kind: .site, homepage: URL(string: "https://www.thingiverse.com"))

    public var source: CatalogSource { Self.source }

    public var capabilities: CatalogCapabilities { [.search, .home, .paging, .network, .download, .needsSignIn] }

    public var status: CatalogProviderStatus {
        get async {
            guard let token = await tokens.token(for: Self.id), !token.isExpired(at: now()) else { return .needsSignIn }
            return .ready
        }
    }

    // MARK: Sign-in

    public var signIn: SiteSignIn { SiteSignIn(source: Self.id, authorize: Self.authorizePage, app: app) }

    public func completeSignIn(callback: URL, state: String) async throws {
        let token: SiteToken
        switch signIn.flow {
        case .implicit: token = try signIn.token(from: callback, state: state, now: now())
        case .code: token = try await signIn.exchange(code: try signIn.code(from: callback, state: state), http: http, now: now())
        }
        await tokens.setToken(token, for: Self.id)
    }

    public func signOut() async { await tokens.setToken(nil, for: Self.id) }

    func accessToken() async throws -> String {
        guard let token = await tokens.token(for: Self.id), !token.isExpired(at: now()) else { throw CatalogError.needsSignIn }
        return token.accessToken
    }

    // MARK: Catalogue

    public func home() async throws -> CatalogHome {
        let featured = CatalogQuery(collection: "featured", pageSize: 12)
        let popular = CatalogQuery(sort: .popular, pageSize: 12)
        async let a = items(matching: featured, after: nil)
        async let b = items(matching: popular, after: nil)
        return CatalogHome(sections: [
            CatalogSection(id: "thingiverse.featured", source: Self.id, title: "Featured on Thingiverse", items: try await a.items, seeAll: featured),
            CatalogSection(id: "thingiverse.popular", source: Self.id, title: "Popular on Thingiverse", items: try await b.items, seeAll: popular),
        ])
    }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        let page = cursor.flatMap { Int($0.value) } ?? 1
        var parameters = ["page": String(page), "per_page": String(min(query.pageSize, 30))]
        let text = [query.text, query.category ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
        let path: String
        if !text.isEmpty {
            let term = text.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? text
            path = "search/\(term)/"
            parameters["type"] = "things"
            switch query.sort {
            case .relevance, .title: parameters["sort"] = "relevant"
            case .newest: parameters["sort"] = "newest"
            case .popular: parameters["sort"] = "popular"
            }
        } else if query.collection == "featured" {
            path = "featured"
        } else {
            path = query.sort == .newest ? "newest" : "popular"
        }
        let answer: TV.Results = try await get(path, parameters)
        let items = answer.hits.map(\.item)
        let more = answer.total.map { page * min(query.pageSize, 30) < $0 } ?? (items.count == min(query.pageSize, 30))
        return CatalogPage(items: items, next: more ? CatalogCursor(String(page + 1)) : nil, total: answer.total)
    }

    public func item(_ key: String) async throws -> CatalogItem {
        async let thing: TV.Thing = get("things/\(key)", [:])
        async let files: [TV.File] = get("things/\(key)/files", [:])
        var item = try await thing.item
        item.files = try await files.compactMap { file in
            guard SiteRequest.printable.contains(SiteRequest.fileExtension(file.name)) else { return nil }
            guard let url = SiteRequest.url(file.download_url) ?? URL(string: "https://api.thingiverse.com/files/\(file.id.value)/download") else { return nil }
            return CatalogFile(name: file.name, url: url, format: SiteRequest.fileExtension(file.name), bytes: file.size,
                               thumbnail: SiteRequest.url(file.thumbnail), modified: SiteRequest.date(file.date),
                               downloads: file.download_count, checksum: file.hash.flatMap { CatalogChecksum(algorithm: .md5, hex: $0) })
        }
        return item
    }

    /// Thingiverse's download link answers with a redirect to the file; the token goes with it.
    public func download(_ file: CatalogFile, of item: CatalogItem) async throws -> CatalogDownload {
        CatalogDownload(url: file.url, headers: ["Authorization": "Bearer \(try await accessToken())"])
    }

    private func get<T: Decodable>(_ path: String, _ parameters: [String: String]) async throws -> T {
        var components = URLComponents(url: Self.api, resolvingAgainstBaseURL: false)!
        components.percentEncodedPath = "/" + path
        if !parameters.isEmpty { components.queryItems = parameters.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(try await accessToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await http.send(request)
        if response.statusCode == 401 { await tokens.setToken(nil, for: Self.id) }
        try SiteRequest.check(response, data: data, site: "Thingiverse")
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw CatalogError.unavailable("Thingiverse sent something Thingforge couldn't read.") }
    }
}

/// Thingiverse's JSON. Search answers `{ total, hits }`; the listings answer a bare array.
enum TV {
    struct Results: Decodable {
        var total: Int?
        var hits: [Thing]
        init(from decoder: any Decoder) throws {
            if let array = try? decoder.singleValueContainer().decode([Thing].self) {
                hits = array
                total = nil
                return
            }
            struct Wrapped: Decodable {
                var total: Int?
                var hits: [Thing]?
            }
            let wrapped = try Wrapped(from: decoder)
            hits = wrapped.hits ?? []
            total = wrapped.total
        }
    }

    struct Thing: Decodable {
        struct Creator: Decodable {
            var name: String?
            var first_name: String?
            var public_url: String?
            var thumbnail: String?
        }
        struct DefaultImage: Decodable {
            struct Size: Decodable {
                var type: String?
                var size: String?
                var url: String?
            }
            var url: String?
            var sizes: [Size]?
        }

        var id: LooseString
        var name: String
        var public_url: String?
        var thumbnail: String?
        var preview_image: String?
        var default_image: DefaultImage?
        var creator: Creator?
        var like_count: Int?
        var download_count: Int?
        var make_count: Int?
        var collect_count: Int?
        var view_count: Int?
        var comment_count: Int?
        var remix_count: Int?
        var license: String?
        var allows_derivatives: Bool?
        var is_derivative: Bool?
        var is_nsfw: Bool?
        var is_ai: Bool?
        var is_featured: Bool?
        var description: String?
        var instructions: String?
        /// Every file in the thing's download, with a direct link; only documents are used.
        var zip_data: ZipData?
        var added: String?
        var modified: String?
        var tags: [LooseTag]?
        var categories: [LooseTag]?

        var item: CatalogItem {
            var flags: Set<CatalogItem.Flag> = []
            if is_nsfw == true { flags.insert(.adult) }
            if is_ai == true { flags.insert(.aiGenerated) }
            if is_featured == true { flags.insert(.staffPick) }
            if is_derivative == true { flags.insert(.remix) }
            if SiteRequest.isPresupported(title: name, tags: (tags ?? []).map(\.name)) { flags.insert(.presupported) }
            var licence = license.map { CatalogLicense.normalized($0) } ?? .unknown
            if let allows_derivatives { licence.derivatives = allows_derivatives }
            let large = default_image?.sizes?.first { $0.type == "display" && $0.size == "large" }?.url ?? default_image?.url ?? preview_image
            let small = default_image?.sizes?.first { $0.type == "thumb" && $0.size == "medium" }?.url ?? thumbnail
            let image = (SiteRequest.url(large) ?? SiteRequest.url(small)).map { CatalogImage(url: $0, thumbnail: SiteRequest.url(small)) }
            let documents: [CatalogLink] = (zip_data?.files ?? []).compactMap { file in
                guard let name = file.name, SiteRequest.documents.contains(SiteRequest.fileExtension(name)),
                      let url = SiteRequest.url(file.url) else { return nil }
                return CatalogLink(title: name, url: url)
            }
            return CatalogItem(
                id: .init(source: ThingiverseProvider.id, key: id.value), title: name,
                summary: description, instructions: instructions.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0.trimmingCharacters(in: .whitespacesAndNewlines) }, creator: creator.flatMap { c in (c.name ?? c.first_name).map { CatalogCreator(name: $0, url: SiteRequest.url(c.public_url), image: SiteRequest.url(c.thumbnail)) } },
                license: licence, images: image.map { [$0] } ?? [], links: documents, pageURL: SiteRequest.url(public_url),
                tags: (tags ?? []).map(\.name).filter { !$0.isEmpty },
                categories: SiteCategories.ids(for: (categories ?? []).map(\.name)),
                published: SiteRequest.date(added), modified: SiteRequest.date(modified),
                metrics: CatalogMetrics(likes: like_count, downloads: download_count, makes: make_count,
                                        views: view_count, comments: comment_count, remixes: remix_count, collects: collect_count),
                flags: flags
            )
        }
    }

    struct ZipData: Decodable {
        struct Entry: Decodable { var name: String?; var url: String? }
        var files: [Entry]?
    }

    struct File: Decodable {
        var id: LooseString
        var name: String
        var size: Int?
        var download_url: String?
        var thumbnail: String?
        /// UTC, "yyyy-MM-dd HH:mm:ss".
        var date: String?
        var download_count: Int?
        /// MD5, as 32 hex digits (forge `spec/catalog-item.md` › File checksums by source).
        var hash: String?
    }
}
