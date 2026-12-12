// SPDX-License-Identifier: MPL-2.0
import Foundation

/// One query across every provider at once, each answer kept with its source so results
/// always say where they're from (forge D-33). Slow or failing sources don't hold up the
/// rest: each gets `timeout`, and its error travels with its group.
public struct FederatedSearch: Sendable {
    public var providers: [any CatalogProvider]
    public var filter: CatalogContentFilter
    public var timeout: Duration

    public init(providers: [any CatalogProvider], filter: CatalogContentFilter = .init(), timeout: Duration = .seconds(10)) {
        self.providers = providers
        self.filter = filter
        self.timeout = timeout
    }

    /// One source's answer.
    public struct Group: Sendable, Identifiable {
        public var source: CatalogSource
        public var items: [CatalogItem]
        public var next: CatalogCursor?
        public var total: Int?
        public var error: CatalogError?
        public var id: CatalogSourceID { source.id }
    }

    public struct Results: Sendable {
        /// In the providers' order; sources with nothing to show are left out unless they failed.
        public var groups: [Group]

        /// One list, taking turns between sources so none crowds out the others, with the
        /// same page linked from two sources shown once.
        public var merged: [CatalogItem] {
            var seen = Set<String>()
            var out: [CatalogItem] = []
            let lists = groups.map(\.items)
            for index in 0..<(lists.map(\.count).max() ?? 0) {
                for list in lists where index < list.count {
                    let item = list[index]
                    let key = item.pageURL?.absoluteString ?? item.id.description
                    if seen.insert(key).inserted { out.append(item) }
                }
            }
            return out
        }
    }

    /// Providers that can answer this query.
    func eligible(for query: CatalogQuery) -> [any CatalogProvider] {
        providers.filter { provider in
            query.text.isEmpty ? provider.capabilities.contains(.browse) || provider.capabilities.contains(.search)
                               : provider.capabilities.contains(.search)
        }
    }

    /// Every source's answer, each as it arrives.
    public func stream(_ query: CatalogQuery) -> AsyncStream<Group> {
        let providers = eligible(for: query)
        let filter = filter, timeout = timeout
        return AsyncStream { continuation in
            let task = Task {
                await withTaskGroup(of: Group.self) { group in
                    for provider in providers {
                        group.addTask { await Self.ask(provider, query: query, cursor: nil, filter: filter, timeout: timeout) }
                    }
                    for await answer in group { continuation.yield(answer) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Every source's answer, once all are in (or timed out).
    public func search(_ query: CatalogQuery) async -> Results {
        let order = providers.map(\.source.id)
        var groups: [Group] = []
        for await group in stream(query) { groups.append(group) }
        groups.sort { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
        return Results(groups: groups.filter { !$0.items.isEmpty || $0.error != nil })
    }

    /// The next page from one source.
    public func more(from source: CatalogSourceID, query: CatalogQuery, after cursor: CatalogCursor) async -> Group? {
        guard let provider = providers.first(where: { $0.source.id == source }) else { return nil }
        return await Self.ask(provider, query: query, cursor: cursor, filter: filter, timeout: timeout)
    }

    static func ask(_ provider: any CatalogProvider, query: CatalogQuery, cursor: CatalogCursor?, filter: CatalogContentFilter, timeout: Duration) async -> Group {
        switch await provider.status {
        case .ready: break
        case .needsSignIn: return Group(source: provider.source, items: [], error: .needsSignIn)
        case .unavailable(let reason): return Group(source: provider.source, items: [], error: .unavailable(reason))
        }
        do {
            let page = try await withTimeout(timeout) { try await provider.items(matching: query, after: cursor) }
            return Group(source: provider.source, items: page.items.filter(filter.allows), next: page.next, total: page.total)
        } catch let error as CatalogError {
            return Group(source: provider.source, items: [], error: error)
        } catch is CancellationError {
            return Group(source: provider.source, items: [], error: .timedOut)
        } catch {
            return Group(source: provider.source, items: [], error: .unavailable(String(describing: error)))
        }
    }
}

/// Runs `work`, giving up with `CatalogError.timedOut` after `timeout`.
func withTimeout<T: Sendable>(_ timeout: Duration, _ work: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await work() }
        group.addTask {
            try await Task.sleep(for: timeout)
            throw CatalogError.timedOut
        }
        defer { group.cancelAll() }
        guard let first = try await group.next() else { throw CatalogError.timedOut }
        return first
    }
}

/// The content policy's filter (forge D-33, `docs/content-policy.md`): weapons and similar stay
/// out. The word list comes from the policy (forge `catalog/content-filter.json`); sites' own
/// markings arrive as `CatalogItem.flags`.
public struct CatalogContentFilter: Sendable, Hashable {
    /// Lowercased words; an item whose title or tags contain one is left out.
    public var blockedTerms: Set<String>
    /// Items with any of these flags are left out. Adult content is out by default.
    public var blockedFlags: Set<CatalogItem.Flag>

    public init(blockedTerms: Set<String> = [], blockedFlags: Set<CatalogItem.Flag> = [.adult]) {
        self.blockedTerms = Set(blockedTerms.map { $0.lowercased() })
        self.blockedFlags = blockedFlags
    }

    public func allows(_ item: CatalogItem) -> Bool {
        if !item.flags.isDisjoint(with: blockedFlags) { return false }
        guard !blockedTerms.isEmpty else { return true }
        let words = Set((item.title + " " + item.tags.joined(separator: " ")).lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
        return words.isDisjoint(with: blockedTerms)
    }
}
