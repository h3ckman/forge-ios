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

    public init(featured: Data, originals: Data, categories: Data) throws {
        let decoder = JSONDecoder()
        let f = try decoder.decode(FeaturedFile.self, from: featured)
        let o = try decoder.decode(OriginalsFile.self, from: originals)
        let c = try decoder.decode(CategoriesFile.self, from: categories)
        guard f.format == 1 else { throw ContentError.unsupportedFormat("featured") }
        guard o.format == 1 else { throw ContentError.unsupportedFormat("originals") }
        guard c.format == 1 else { throw ContentError.unsupportedFormat("categories") }

        let items = f.items.map { $0.item(source: .featured) }
        let byKey = Dictionary(uniqueKeysWithValues: items.map { ($0.id.key, $0) })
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
        self.originals = o.items.map { $0.item(source: .originals) }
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
    struct Section: Decodable { var id: String; var title: String; var subtitle: String?; var items: [String] }
    var format: Int
    var updated: String
    var stories: [Story]
    var sections: [Section]
    var items: [ItemEntry]
}

private struct OriginalsFile: Decodable {
    var format: Int
    var items: [ItemEntry]
}

private struct CategoriesFile: Decodable {
    var format: Int
    var categories: [CatalogCategory]
}

/// One item as forge's catalogue files write it.
private struct ItemEntry: Decodable {
    struct License: Decodable { var id: String; var name: String; var url: URL?; var terms: String? }
    struct File: Decodable { var name: String; var url: URL; var format: String?; var bytes: Int?; var units: LengthUnit?; var dimensions: [Double]? }

    var id: String
    var title: String
    var summary: String?
    var creator: CatalogCreator?
    var license: License
    var page: URL?
    var images: [URL]?
    var files: [File]?
    var links: [CatalogLink]?
    var dimensions: [Double]?
    var tags: [String]?
    var categories: [String]?
    var notes: [String]?
    var tested: Bool?
    var added: String?
    // Originals
    var shape: ShapeRecipe.Kind?
    var parameters: [ShapeRecipe.Parameter]?
    var rules: [ShapeRecipe.Rule]?

    func item(source: CatalogSourceID) -> CatalogItem {
        let recipe = shape.map { ShapeRecipe(kind: $0, parameters: parameters ?? [], rules: rules ?? []) }
        return CatalogItem(
            id: .init(source: source, key: id),
            title: title,
            summary: summary,
            creator: creator,
            license: CatalogLicense(id: license.id, name: license.name, url: license.url, terms: license.terms),
            images: (images ?? []).map { CatalogImage(url: $0) },
            files: (files ?? []).map { CatalogFile(name: $0.name, url: $0.url, format: $0.format, bytes: $0.bytes, units: $0.units ?? .millimeters, dimensions: Dimensions($0.dimensions)) },
            links: links ?? [],
            pageURL: page,
            dimensions: Dimensions(dimensions) ?? recipe.map { $0.dimensions($0.defaults) },
            tags: tags ?? [],
            categories: categories ?? [],
            notes: notes ?? [],
            testPrinted: tested ?? false,
            published: added.flatMap(Self.day),
            shape: recipe
        )
    }

    static func day(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
