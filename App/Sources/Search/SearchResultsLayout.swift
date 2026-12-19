// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import PrinterKit

/// What Search's results show, in order: the top result, Your Library, each source that answered
/// (a failed one keeps its section), the printer's files and help. Pure, so it's tested without
/// a screen.
struct SearchResultsLayout {
    /// A section, in the order the results show them.
    enum Kind: Hashable {
        case top, library
        case source(CatalogSourceID)
        case printerFiles, help
    }

    /// One source's answer: up to five models, See All when it has more, or why it failed.
    struct SourceSection: Identifiable {
        let source: CatalogSource
        let items: [CatalogItem]
        let seeAll: Bool
        let error: CatalogError?
        var id: CatalogSourceID { source.id }
    }

    /// How many rows each section shows before See All.
    static let perSource = 5

    /// The best match, shown big at the top and not again in its source's section.
    let top: CatalogItem?
    /// The person's projects that match (the `.recent` source).
    let library: [CatalogItem]
    /// Whether Your Library has more than it shows.
    let librarySeeAll: Bool
    let sources: [SourceSection]
    /// The printer's files that match, up to five; scope All only.
    let printerFiles: [RemoteFile]
    let printerSeeAll: Bool
    /// Help pages whose title or text match; scope All only.
    let help: [HelpPage]

    /// - Parameters:
    ///   - groups: The sources' answers as they came; laid out in `order`, the catalog's source order.
    ///   - printerFiles: Every file on the selected printer, when it's connected and has been read.
    init(query: String, groups: [FederatedSearch.Group], order: [CatalogSourceID], scope: SearchScope,
         printerFiles: [RemoteFile] = [], helpPages: [HelpPage] = []) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let ordered = groups.sorted { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
        let catalogGroups = ordered.filter { $0.id != .recent }
        let top = Self.topResult(query: query, in: catalogGroups)
        self.top = top

        let recent = ordered.first { $0.id == .recent }?.items ?? []
        library = Array(recent.prefix(Self.perSource))
        librarySeeAll = recent.count > Self.perSource

        sources = catalogGroups.compactMap { group in
            let seeAll = group.items.count > Self.perSource || group.next != nil
            let items = group.items.filter { $0.id != top?.id }.prefix(Self.perSource)
            guard !items.isEmpty || group.error != nil || seeAll else { return nil }
            return SourceSection(source: group.source, items: Array(items), seeAll: seeAll, error: group.error)
        }

        let files = scope == .all ? printerFiles.filter { $0.path.localizedCaseInsensitiveContains(query) } : []
        self.printerFiles = Array(files.prefix(Self.perSource))
        printerSeeAll = files.count > Self.perSource

        help = scope == .all && !query.isEmpty
            ? helpPages.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.markdown.localizedCaseInsensitiveContains(query) }
            : []
    }

    /// The sections in order, as the results show them.
    var sections: [Kind] {
        var kinds: [Kind] = []
        if top != nil { kinds.append(.top) }
        if !library.isEmpty { kinds.append(.library) }
        kinds += sources.map { .source($0.id) }
        if !printerFiles.isEmpty { kinds.append(.printerFiles) }
        if !help.isEmpty { kinds.append(.help) }
        return kinds
    }

    /// Nothing to show and nothing failed: once every source has answered, "No Results".
    var isEmpty: Bool { sections.isEmpty }

    /// The first item whose title is the query (case and accents folded), else whose title starts
    /// with it, else the first item of the first source with any.
    static func topResult(query: String, in groups: [FederatedSearch.Group]) -> CatalogItem? {
        let key = folded(query)
        let items = groups.flatMap(\.items)
        guard !key.isEmpty else { return items.first }
        return items.first { folded($0.title) == key } ?? items.first { folded($0.title).hasPrefix(key) } ?? items.first
    }

    static func folded(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
