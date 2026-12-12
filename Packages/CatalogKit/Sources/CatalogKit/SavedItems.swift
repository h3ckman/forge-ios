// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What the person saved from any source: a snapshot of each item's metadata (title,
/// licence, creator, links), kept in one JSON file on this device. Files aren't saved here;
/// adding a model to Projects downloads it there.
public actor SavedItems {
    public struct Entry: Codable, Hashable, Sendable {
        public var item: CatalogItem
        public var saved: Date
    }

    private let file: URL?
    private var entries: [Entry]

    /// `file` nil keeps everything in memory (tests, previews).
    public init(file: URL?) {
        self.file = file
        if let file, let data = try? Data(contentsOf: file),
           let decoded = try? JSONDecoder.catalog.decode([Entry].self, from: data) {
            entries = decoded
        } else {
            entries = []
        }
    }

    /// Newest first.
    public var items: [CatalogItem] { entries.sorted { $0.saved > $1.saved }.map(\.item) }

    public func contains(_ id: CatalogItem.ID) -> Bool { entries.contains { $0.item.id == id } }

    public func save(_ item: CatalogItem, at date: Date = .now) throws {
        entries.removeAll { $0.item.id == item.id }
        entries.append(Entry(item: item, saved: date))
        try write()
    }

    public func remove(_ id: CatalogItem.ID) throws {
        entries.removeAll { $0.item.id == id }
        try write()
    }

    private func write() throws {
        guard let file else { return }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder.catalog.encode(entries).write(to: file, options: .atomic)
    }
}

/// Saved, as a source: searchable alongside the rest, and a row on the home.
public struct SavedProvider: CatalogProvider {
    public let store: SavedItems
    public let source: CatalogSource

    public init(store: SavedItems, name: String = "Saved") {
        self.store = store
        source = CatalogSource(id: .saved, name: name, kind: .personal)
    }

    public var capabilities: CatalogCapabilities { [.search, .home, .paging] }

    public func home() async throws -> CatalogHome {
        let items = await store.items
        guard !items.isEmpty else { return CatalogHome() }
        return CatalogHome(sections: [CatalogSection(id: "saved", source: .saved, title: source.name, items: Array(items.prefix(12)), seeAll: CatalogQuery())])
    }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        LocalSearch.page(await store.items, query: query, after: cursor)
    }

    /// Saved items keep their original source's id; `key` is that id's description.
    public func item(_ key: String) async throws -> CatalogItem {
        guard let item = await store.items.first(where: { $0.id.description == key }) else { throw CatalogError.notFound }
        return item
    }
}

extension JSONEncoder {
    static var catalog: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var catalog: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
