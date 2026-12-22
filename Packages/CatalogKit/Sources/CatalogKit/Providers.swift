// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Featured (forge D-33 stage 3): a curated list kept in forge, shipped with the app. Files
/// download straight from where the list points (NASA's repository for the first set).
public struct FeaturedProvider: CatalogProvider {
    public let list: FeaturedList
    public let allCategories: [CatalogCategory]
    public let source: CatalogSource

    public init(content: CatalogContent, name: String = "Featured") {
        list = content.featured
        allCategories = content.categories
        source = CatalogSource(id: .featured, name: name, kind: .curated)
    }

    public var capabilities: CatalogCapabilities { [.search, .browse, .home, .download, .paging] }

    public func home() async throws -> CatalogHome { CatalogHome(stories: list.stories, sections: list.sections) }

    public func categories() async throws -> [CatalogCategory] { allCategories.used(by: list.items) }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        var items = list.items
        if let collection = query.collection {
            guard let keys = list.sectionItems[collection] else { throw CatalogError.notFound }
            items = keys.compactMap { key in list.items.first { $0.id.key == key } }
        }
        return LocalSearch.page(items, query: query, after: cursor)
    }

    public func item(_ key: String) async throws -> CatalogItem {
        guard let item = list.items.first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}

/// Thingforge Originals (forge D-33 stage 2): our own models. Designed ones are files in forge
/// (`catalog/originals/`), downloaded like Featured's; simple shapes carry only their generator
/// and values (`CatalogItem.generator`), which the app builds on the device, so they're
/// adjustable and need no download.
public struct OriginalsProvider: CatalogProvider {
    public let originals: [CatalogItem]
    public let allCategories: [CatalogCategory]
    public let source: CatalogSource

    public init(content: CatalogContent, name: String = "Thingforge Originals") {
        originals = content.originals
        allCategories = content.categories
        source = CatalogSource(id: .originals, name: name, kind: .original)
    }

    public var capabilities: CatalogCapabilities { [.search, .browse, .home, .build, .download] }

    public func home() async throws -> CatalogHome {
        CatalogHome(sections: [CatalogSection(id: "originals.shapes", source: .originals, title: source.name, items: originals, seeAll: CatalogQuery())])
    }

    public func categories() async throws -> [CatalogCategory] { allCategories.used(by: originals) }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        LocalSearch.page(originals, query: query, after: cursor)
    }

    public func item(_ key: String) async throws -> CatalogItem {
        guard let item = originals.first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}

/// A provider over a list the app keeps, read fresh on every call: Recent (projects and
/// imports on this device) and anything similar. Never reaches the network.
public struct ListProvider: CatalogProvider {
    public let source: CatalogSource
    let list: @Sendable () async -> [CatalogItem]

    public init(source: CatalogSource, items: @escaping @Sendable () async -> [CatalogItem]) {
        self.source = source
        list = items
    }

    public var capabilities: CatalogCapabilities { [.search, .paging] }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        LocalSearch.page(await list(), query: query, after: cursor)
    }

    public func item(_ key: String) async throws -> CatalogItem {
        guard let item = await list().first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}

extension [CatalogCategory] {
    /// The categories some item is in, in vocabulary order.
    func used(by items: [CatalogItem]) -> [CatalogCategory] {
        let used = Set(items.flatMap(\.categories))
        return filter { used.contains($0.id) }
    }
}
