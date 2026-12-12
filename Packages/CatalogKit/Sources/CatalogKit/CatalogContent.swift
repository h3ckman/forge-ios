// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Thingforge's own catalogue content, from forge `catalog/` (copied into `Content/` by
/// `sync-catalog.py`, so the list ships with the app and opening Discover asks no server):
/// the Featured list, the Originals, and the shared categories.
public struct CatalogContent: Sendable, Hashable {
    public var featured: FeaturedList
    public var originals: [CatalogItem]
    public var categories: [CatalogCategory]

    public init(featured: FeaturedList, originals: [CatalogItem], categories: [CatalogCategory]) {
        self.featured = featured
        self.originals = originals
        self.categories = categories
    }

    public enum ContentError: Error, Equatable {
        case unsupportedFormat(String)
        case missing(String)
        case unknownItem(String)
    }

    /// The copy shipped in this package.
    public static func bundled() throws -> CatalogContent {
        func read(_ name: String) throws -> Data {
            guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Content") else {
                throw ContentError.missing(name)
            }
            return try Data(contentsOf: url)
        }
        return try CatalogContent(featured: read("featured"), originals: read("originals"), categories: read("categories"))
    }

    /// The format of forge's `featured.json` and `originals.json` this reads: their items are
    /// shared catalogue items (forge `spec/catalog-item.schema.json`).
    public static let listFormat = 2

    public init(featured: Data, originals: Data, categories: Data) throws {
        let decoder = JSONDecoder()
        let f = try decoder.decode(FeaturedFile.self, from: featured)
        let o = try decoder.decode(OriginalsFile.self, from: originals)
        let c = try decoder.decode(CategoriesFile.self, from: categories)
        guard f.format == Self.listFormat else { throw ContentError.unsupportedFormat("featured") }
        guard o.format == Self.listFormat else { throw ContentError.unsupportedFormat("originals") }
        guard c.format == 1 else { throw ContentError.unsupportedFormat("categories") }

        let items = f.items
        let byKey = Dictionary(items.map { ($0.id.key, $0) }, uniquingKeysWith: { first, _ in first })
        func lookup(_ key: String) throws -> CatalogItem {
            guard let item = byKey[key] else { throw ContentError.unknownItem(key) }
            return item
        }
        self.featured = FeaturedList(
            updated: f.updated,
            items: items,
            stories: try f.stories.map { CatalogStory(id: $0.id, kicker: $0.kicker, title: $0.title, body: $0.body, item: try lookup($0.item)) },
            sections: try f.sections.map { s in
                CatalogSection(id: "featured.\(s.id)", source: .featured, title: s.title, subtitle: s.subtitle,
                               items: try s.items.map(lookup), seeAll: CatalogQuery(collection: "featured.\(s.id)"))
            },
            sectionItems: Dictionary(uniqueKeysWithValues: f.sections.map { ("featured.\($0.id)", $0.items) })
        )
        self.originals = o.items
        self.categories = c.categories
    }
}

/// The Featured list as forge keeps it.
public struct FeaturedList: Sendable, Hashable {
    public var updated: String
    public var items: [CatalogItem]
    public var stories: [CatalogStory]
    public var sections: [CatalogSection]
    /// Each section's item keys, in order, for See all.
    public var sectionItems: [String: [String]]
}

// MARK: - The files' shapes

private struct FeaturedFile: Decodable {
    struct Story: Decodable { var id: String; var kicker: String?; var title: String; var body: String; var item: String }
    /// Stories and sections name items by their key in this list.
    struct Section: Decodable { var id: String; var title: String; var subtitle: String?; var items: [String] }
    var format: Int
    var updated: String
    var stories: [Story]
    var sections: [Section]
    var items: [CatalogItem]
}

private struct OriginalsFile: Decodable {
    var format: Int
    var items: [CatalogItem]
}

private struct CategoriesFile: Decodable {
    var format: Int
    var categories: [CatalogCategory]
}
