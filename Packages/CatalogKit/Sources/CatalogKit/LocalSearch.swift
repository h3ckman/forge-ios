// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Search and paging over a list held in memory, for the providers without a server of their
/// own (Featured, Originals, Saved, Recent).
public enum LocalSearch {
    /// How well an item matches the terms: 0 when some term matches nothing.
    public static func score(_ item: CatalogItem, terms: [String]) -> Int {
        guard !terms.isEmpty else { return 1 }
        let title = item.title.lowercased()
        let tags = item.tags.map { $0.lowercased() }
        let rest = [item.summary ?? "", item.creator?.name ?? "", item.categories.joined(separator: " ")].joined(separator: " ").lowercased()
        var total = 0
        for term in terms {
            var best = 0
            if title.split(separator: " ").contains(where: { $0.hasPrefix(term) }) { best = 4 }
            else if title.contains(term) { best = 3 }
            if best < 3, tags.contains(where: { $0.hasPrefix(term) }) { best = 3 }
            if best == 0, rest.contains(term) { best = 1 }
            guard best > 0 else { return 0 }
            total += best
        }
        return total
    }

    public static func page(_ items: [CatalogItem], query: CatalogQuery, after cursor: CatalogCursor?) -> CatalogPage {
        let terms = query.terms
        var matched = items.compactMap { item -> (CatalogItem, Int)? in
            if let category = query.category, !item.categories.contains(category) { return nil }
            let s = score(item, terms: terms)
            return s > 0 ? (item, s) : nil
        }
        switch query.sort {
        case .relevance:
            if !terms.isEmpty { matched = matched.enumerated().sorted { ($0.element.1, -$0.offset) > ($1.element.1, -$1.offset) }.map(\.element) }
        case .newest: matched.sort { ($0.0.published ?? .distantPast) > ($1.0.published ?? .distantPast) }
        case .popular: matched.sort { ($0.0.metrics?.downloads ?? 0) > ($1.0.metrics?.downloads ?? 0) }
        case .title: matched.sort { $0.0.title.localizedCaseInsensitiveCompare($1.0.title) == .orderedAscending }
        }
        let start = cursor.flatMap { Int($0.value) } ?? 0
        let size = max(query.pageSize, 1)
        let slice = matched.dropFirst(start).prefix(size).map(\.0)
        let end = start + slice.count
        return CatalogPage(items: Array(slice), next: end < matched.count ? CatalogCursor(String(end)) : nil, total: matched.count)
    }
}
