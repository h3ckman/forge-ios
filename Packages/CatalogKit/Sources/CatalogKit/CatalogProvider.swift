// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One catalogue: Featured, Originals, Saved, Recent, or a site through its official API
/// (forge D-33). The app holds `any CatalogProvider` and asks for capabilities, never for a
/// provider type, so a new site is one new conformance.
public protocol CatalogProvider: Sendable {
    var source: CatalogSource { get }
    var capabilities: CatalogCapabilities { get }
    /// Whether it can answer now: a site may need the person to sign in first (forge D-59).
    var status: CatalogProviderStatus { get async }

    /// What the source puts forward: stories for the today card and rows of items.
    func home() async throws -> CatalogHome
    /// The shared categories this source has items in.
    func categories() async throws -> [CatalogCategory]
    /// A page of items matching the query; pass the last page's `next` for more.
    func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage
    /// One item with everything the source knows, for the model page.
    func item(_ key: String) async throws -> CatalogItem
    /// The request that fetches a file now: signed links, the person's sign-in. Never cached.
    func download(_ file: CatalogFile, of item: CatalogItem) async throws -> CatalogDownload
}

public extension CatalogProvider {
    var status: CatalogProviderStatus { get async { .ready } }
    func home() async throws -> CatalogHome { CatalogHome() }
    func categories() async throws -> [CatalogCategory] { [] }
    func download(_ file: CatalogFile, of item: CatalogItem) async throws -> CatalogDownload {
        guard capabilities.contains(.download) else { throw CatalogError.unsupported }
        return CatalogDownload(url: file.url)
    }
}

public enum CatalogProviderStatus: Hashable, Sendable {
    case ready
    /// Signing in to the site would make it answer; the UI offers it where the source shows.
    case needsSignIn
    /// Can't answer for now; the reason is for people.
    case unavailable(String)
}

/// What a provider can do; the UI offers only what's here.
public struct CatalogCapabilities: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// Answers text queries.
    public static let search = CatalogCapabilities(rawValue: 1 << 0)
    /// Lists items by category.
    public static let browse = CatalogCapabilities(rawValue: 1 << 1)
    /// Has stories and rows for the home.
    public static let home = CatalogCapabilities(rawValue: 1 << 2)
    /// Files download straight into the person's projects.
    public static let download = CatalogCapabilities(rawValue: 1 << 3)
    /// Only pages to open in the browser; no files (Cults3D, Printables links).
    public static let linkOnly = CatalogCapabilities(rawValue: 1 << 4)
    /// Downloads, or everything, need the person to sign in to the site.
    public static let needsSignIn = CatalogCapabilities(rawValue: 1 << 5)
    /// Builds its models on the device (Originals).
    public static let build = CatalogCapabilities(rawValue: 1 << 6)
    /// Results come in pages; `CatalogPage.next` may be set.
    public static let paging = CatalogCapabilities(rawValue: 1 << 7)
    /// Reaches the network; local providers don't.
    public static let network = CatalogCapabilities(rawValue: 1 << 8)
}

/// A request for items: text, category, order, page size. Empty text lists everything.
public struct CatalogQuery: Hashable, Codable, Sendable {
    public enum Sort: String, Codable, Sendable { case relevance, newest, popular, title }

    public var text: String
    public var category: String?
    /// A list the source names, such as a home row or a site's collection.
    public var collection: String?
    public var sort: Sort
    public var pageSize: Int

    public init(text: String = "", category: String? = nil, collection: String? = nil, sort: Sort = .relevance, pageSize: Int = 24) {
        self.text = text
        self.category = category
        self.collection = collection
        self.sort = sort
        self.pageSize = pageSize
    }

    public var terms: [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}

/// An opaque position in a source's results.
public struct CatalogCursor: Hashable, Codable, Sendable {
    public var value: String
    public init(_ value: String) { self.value = value }
}

public struct CatalogPage: Hashable, Codable, Sendable {
    public var items: [CatalogItem]
    public var next: CatalogCursor?
    /// The source's own count, when it reports one.
    public var total: Int?
    public init(items: [CatalogItem], next: CatalogCursor? = nil, total: Int? = nil) {
        self.items = items
        self.next = next
        self.total = total
    }
}

/// A row on the home: a title and a few items, and where See all goes.
public struct CatalogSection: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var source: CatalogSourceID
    public var title: String
    public var subtitle: String?
    public var items: [CatalogItem]
    /// The query See all runs against the same source.
    public var seeAll: CatalogQuery?

    public init(id: String, source: CatalogSourceID, title: String, subtitle: String? = nil, items: [CatalogItem], seeAll: CatalogQuery? = nil) {
        self.id = id
        self.source = source
        self.title = title
        self.subtitle = subtitle
        self.items = items
        self.seeAll = seeAll
    }
}

/// A short editorial piece for the today card, pointing at one item.
public struct CatalogStory: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var kicker: String?
    public var title: String
    public var body: String
    public var item: CatalogItem

    public init(id: String, kicker: String? = nil, title: String, body: String, item: CatalogItem) {
        self.id = id
        self.kicker = kicker
        self.title = title
        self.body = body
        self.item = item
    }
}

public struct CatalogHome: Hashable, Codable, Sendable {
    public var stories: [CatalogStory]
    public var sections: [CatalogSection]
    public init(stories: [CatalogStory] = [], sections: [CatalogSection] = []) {
        self.stories = stories
        self.sections = sections
    }
}

/// A category from the shared vocabulary (forge `catalog/categories.json`). Sites map their
/// own categories onto these, so browsing works the same across sources.
public struct CatalogCategory: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// How to fetch a file right now.
public struct CatalogDownload: Hashable, Sendable {
    public var url: URL
    /// Headers the request needs, such as the person's own access token. Never logged or cached.
    public var headers: [String: String]
    public init(url: URL, headers: [String: String] = [:]) {
        self.url = url
        self.headers = headers
    }
}

public enum CatalogError: Error, Hashable, Sendable {
    case notFound
    case unsupported
    /// The person needs to sign in to the site first.
    case needsSignIn
    case rateLimited(retryAfter: Double?)
    /// The source couldn't answer; the reason is for people.
    case unavailable(String)
    case timedOut
}
