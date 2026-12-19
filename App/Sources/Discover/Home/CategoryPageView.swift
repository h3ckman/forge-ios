// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// A category across every source that has it: one shelf per source, each with See All into
/// that source's list, and a note in place of a source that failed. Saved and your projects
/// stay out, as on today's page.
struct CategoryPageView: View {
    /// One source's answer, as the page lays it out.
    private struct SourceShelf: Identifiable {
        var source: CatalogSource
        var entries: [CatalogBrowserEntry]
        var error: CatalogError?
        var id: CatalogSourceID { source.id }

        init(source: CatalogSource, entries: [CatalogBrowserEntry], error: CatalogError? = nil) {
            self.source = source
            self.entries = entries
            self.error = error
        }

        init(_ group: FederatedSearch.Group) {
            self.init(source: group.source, entries: group.items.map(CatalogBrowserEntry.init), error: group.error)
        }
    }

    let category: CatalogCategory
    let model: DiscoverModel
    let sites: DiscoverSites
    let sourcesRequest: DiscoverSourcesRequest
    let zoom: Namespace.ID
    @State private var results: FederatedSearch.Results?
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = DiscoverColumns(layout: layout, typeSize: typeSize)
        ContentStateView(phase, placement: .centered) {
            ScrollView {
                shelves((results?.groups ?? []).map(SourceShelf.init), columns: columns)
            }
            .refreshable { await load() }
        } placeholder: {
            ScrollView {
                shelves(Self.placeholders, columns: columns)
            }
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.large)
        .task { if results == nil { await load() } }
    }

    private var phase: ContentPhase {
        guard let results else { return .loading(.redacted) }
        guard results.groups.isEmpty else { return .content }
        return .empty(ContentMessage(Text("Nothing Here Yet", tableName: "Discover", comment: "A category is empty: title"),
                                     systemImage: CategoryLook.look(category.id).systemImage,
                                     description: Text("Models from connected sites will show here too.", tableName: "Discover",
                                                       comment: "A category is empty: why")))
    }

    private func shelves(_ groups: [SourceShelf], columns: DiscoverColumns) -> some View {
        LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
            ForEach(groups) { group in
                if let error = group.error {
                    DiscoverSourceNoteView(note: .init(source: group.source.id, name: group.source.name, kind: group.source.kind, error: error),
                                           retry: { await load() }, signIn: { sourcesRequest.open() })
                        .padding(.horizontal, columns.margin)
                } else {
                    CatalogShelfSectionView(title: Text(verbatim: group.source.name),
                                            seeAll: .list(title: group.source.name, source: group.source.id,
                                                          query: CatalogQuery(category: category.id)),
                                            data: group.entries, columns: columns.models,
                                            margin: columns.margin) { entry in
                        CardLink(value: entry.id, zoomIn: zoom) { CatalogModelCardView(item: entry.item, model: model) }
                            .contextMenu {
                                CatalogCardMenuView(item: entry.item, model: model, sites: sites)
                            } preview: {
                                CatalogModelCardView(item: entry.item, model: model).frame(width: CardSize.large.minimumWidth * 1.4)
                            }
                    }
                }
            }
        }
        .padding(.vertical, Tokens.Spacing.l)
    }

    private func load() async {
        var all = await model.catalog.search.search(CatalogQuery(category: category.id, pageSize: 60))
        all.groups.removeAll { [.saved, .recent].contains($0.id) }
        results = all
    }

    /// Two shelves laid out with sample cards, redacted while the sources answer (UI-47).
    private static let placeholders: [SourceShelf] = [
        SourceShelf(source: CatalogSource(id: .featured, name: "Featured", kind: .curated), entries: CatalogBrowserEntry.placeholders),
        SourceShelf(source: CatalogSource(id: .originals, name: "Thingforge Originals", kind: .original),
                    entries: CatalogBrowserEntry.placeholders),
    ]
}
