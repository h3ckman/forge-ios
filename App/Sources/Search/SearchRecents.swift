// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The searches kept on this device, newest first: up to 20, of which the landing shows the
/// latest three, with See All and Clear. Stored as JSON text in `UserDefaults` under `key`
/// (`@AppStorage`), never synced. A query is kept when a result or See All is opened, or the
/// person presses Search.
struct SearchRecents: Equatable, RawRepresentable {
    static let key = "search.recents"
    /// How many are kept.
    static let limit = 20
    /// How many the landing shows.
    static let shown = 3

    /// Newest first.
    private(set) var all: [String]

    init(_ all: [String] = []) {
        self.all = []
        for query in all.reversed() { add(query) }
    }

    init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8), let all = try? JSONDecoder().decode([String].self, from: data) else { return nil }
        self.init(all)
    }

    var rawValue: String {
        (try? JSONEncoder().encode(all)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }

    /// What the landing shows.
    var latest: [String] { Array(all.prefix(Self.shown)) }

    /// Whether See All has more than the landing shows.
    var hasMore: Bool { all.count > Self.shown }

    var isEmpty: Bool { all.isEmpty }

    /// Keeps `query` as the newest; the same words typed differently (case, accents, spaces)
    /// count once, written as the latest time.
    mutating func add(_ query: String) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        remove(query)
        all.insert(query, at: 0)
        if all.count > Self.limit { all.removeLast(all.count - Self.limit) }
    }

    mutating func remove(_ query: String) {
        let key = Self.folded(query)
        all.removeAll { Self.folded($0) == key }
    }

    mutating func clear() { all = [] }

    private static func folded(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
