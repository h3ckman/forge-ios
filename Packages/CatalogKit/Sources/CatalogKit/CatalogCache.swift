// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Remembers what sources said (homes, pages, items) for a while, so Discover opens at once and
/// a site isn't asked twice. Metadata only: files and download links are never cached
/// (forge `docs/research/catalogue-apis.md`: some sites forbid redistributing files, and their
/// links expire).
public actor CatalogCache {
    struct Entry: Codable {
        var stored: Date
        var data: Data
    }

    private let directory: URL?
    private var memory: [String: Entry] = [:]
    private let now: @Sendable () -> Date

    /// `directory` nil keeps entries in memory only.
    public init(directory: URL?, now: @escaping @Sendable () -> Date = { .now }) {
        self.directory = directory
        self.now = now
    }

    public func value<T: Codable & Sendable>(_ type: T.Type, for key: String, maxAge: Duration) -> T? {
        let entry = memory[key] ?? readFromDisk(key)
        guard let entry else { return nil }
        let age = now().timeIntervalSince(entry.stored)
        guard age >= 0, age <= Double(maxAge.components.seconds) else { return nil }
        memory[key] = entry
        return try? JSONDecoder.catalog.decode(T.self, from: entry.data)
    }

    public func store<T: Codable & Sendable>(_ value: T, for key: String) {
        guard let data = try? JSONEncoder.catalog.encode(value) else { return }
        let entry = Entry(stored: now(), data: data)
        memory[key] = entry
        guard let file = file(for: key) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder.catalog.encode(entry).write(to: file, options: .atomic)
    }

    public func removeAll() {
        memory = [:]
        if let directory { try? FileManager.default.removeItem(at: directory) }
    }

    private func readFromDisk(_ key: String) -> Entry? {
        guard let file = file(for: key), let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder.catalog.decode(Entry.self, from: data)
    }

    private func file(for key: String) -> URL? {
        directory?.appendingPathComponent(Self.fileName(key)).appendingPathExtension("json")
    }

    /// A stable file name for a key: 64-bit FNV-1a, in hex.
    static func fileName(_ key: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16)
    }
}

/// Puts a cache in front of any provider. Downloads pass straight through.
public struct CachingProvider: CatalogProvider {
    public let base: any CatalogProvider
    public let cache: CatalogCache
    public let maxAge: Duration

    public init(_ base: any CatalogProvider, cache: CatalogCache, maxAge: Duration = .seconds(6 * 3600)) {
        self.base = base
        self.cache = cache
        self.maxAge = maxAge
    }

    public var source: CatalogSource { base.source }
    public var capabilities: CatalogCapabilities { base.capabilities }
    public var status: CatalogProviderStatus { get async { await base.status } }

    private func cached<T: Codable & Sendable>(_ key: String, _ fetch: () async throws -> T) async throws -> T {
        let key = "\(source.id)|\(key)"
        if let hit = await cache.value(T.self, for: key, maxAge: maxAge) { return hit }
        let value = try await fetch()
        await cache.store(value, for: key)
        return value
    }

    public func home() async throws -> CatalogHome { try await cached("home") { try await base.home() } }

    public func categories() async throws -> [CatalogCategory] { try await cached("categories") { try await base.categories() } }

    public func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        let key = "items|\(query.text)|\(query.category ?? "")|\(query.collection ?? "")|\(query.sort.rawValue)|\(query.pageSize)|\(cursor?.value ?? "")"
        return try await cached(key) { try await base.items(matching: query, after: cursor) }
    }

    public func item(_ key: String) async throws -> CatalogItem { try await cached("item|\(key)") { try await base.item(key) } }

    public func download(_ file: CatalogFile, of item: CatalogItem) async throws -> CatalogDownload {
        try await base.download(file, of: item)
    }
}
