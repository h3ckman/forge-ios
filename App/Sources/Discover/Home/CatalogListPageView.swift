// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// See All for one source: its models as a grid of cards, the next page loading as the last card
/// shows. Loading more, and its failure, sit in a banner at the bottom, since the browser has no
/// footer.
struct CatalogListPageView: View {
    let title: String
    let source: CatalogSourceID
    let query: CatalogQuery
    let model: DiscoverModel
    let sites: DiscoverSites
    let zoom: Namespace.ID
    @State private var entries: [CatalogBrowserEntry] = []
    @State private var next: CatalogCursor?
    @State private var loaded = false
    @State private var loadingMore = false
    /// Why the first page failed; the page says so in place of the grid.
    @State private var failure: String?
    @State private var moreFailed = false
    @State private var selection: Set<CatalogRoute> = []

    var body: some View {
        ContentStateView(phase) {
            CollectionBrowser(loaded ? entries : CatalogBrowserEntry.placeholders, layout: .grid, selection: $selection, isSelecting: false,
                              minimumWidth: CardSize.regular.minimumWidth, isLoading: !loaded, zoom: zoom, route: \.id) { entry in
                CatalogModelCardView(item: entry.item, model: model)
                    .onAppear { if loaded, entry == entries.last, next != nil { Task { await loadMore() } } }
            } row: { entry in
                MediaRow(Text(verbatim: entry.item.title), subtitle: entry.item.creator.map { Text(verbatim: $0.name) }) {
                    CatalogArtwork(item: entry.item, model: model, aspect: 1)
                }
            } menu: { entry in
                CatalogCardMenuView(item: entry.item, model: model, sites: sites)
            } preview: { entry in
                CatalogModelCardView(item: entry.item, model: model).frame(width: CardSize.large.minimumWidth * 1.4)
            }
            .safeAreaInset(edge: .bottom) { banner }
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await loadMore() } }
    }

    private var phase: ContentPhase {
        guard loaded else { return .content }
        if let failure, entries.isEmpty {
            return .failed(ContentMessage(Text("Couldn't Load \(title)", tableName: "Discover", comment: "A list failed to load; its title"),
                                          systemImage: "exclamationmark.icloud", description: Text(verbatim: failure),
                                          action: .init(Text("Try Again", tableName: "Discover", comment: "A failed list: loads it again"),
                                                        systemImage: "arrow.clockwise") { Task { await retry() } }),
                           details: nil)
        }
        guard entries.isEmpty else { return .content }
        if source == .saved {
            return .empty(ContentMessage(Text("Nothing Saved Yet", tableName: "Discover", comment: "Saved is empty: title"),
                                         systemImage: "bookmark",
                                         description: Text("Tap Save on any model to keep it here. Saved models stay on this device.",
                                                           tableName: "Discover", comment: "Saved is empty: what to do")))
        }
        return .empty(ContentMessage(Text("Nothing Here Yet", tableName: "Discover", comment: "A list is empty: title"),
                                     systemImage: "square.grid.2x2"))
    }

    /// Loading the next page, or its failure, while there are cards above it (transient, SWIFTUI-28).
    @ViewBuilder private var banner: some View {
        if loadingMore {
            ProgressView { Text("Loading more…", tableName: "Discover", comment: "A list is loading its next page") }
                .progressViewStyle(.circular)
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity)
                .background(.bar)
        } else if moreFailed {
            HStack(spacing: Tokens.Spacing.s) {
                Text("Couldn't load more.", tableName: "Discover", comment: "A list's next page failed")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button {
                    moreFailed = false
                    Task { await loadMore() }
                } label: {
                    Text("Try Again", tableName: "Discover", comment: "A list's next page failed: loads it again")
                }
                .actionButton(.secondary)
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }

    private func retry() async {
        failure = nil
        loaded = false
        await loadMore()
    }

    private func loadMore() async {
        guard !loadingMore else { return }
        guard let provider = model.catalog.provider(for: source) else { loaded = true; return }
        let isFirst = entries.isEmpty
        loadingMore = !isFirst
        defer { loadingMore = false }
        do {
            let page = try await provider.items(matching: query, after: next)
            entries += page.items.filter(model.catalog.search.filter.allows).map(CatalogBrowserEntry.init)
            next = page.next
        } catch {
            let name = model.source(source)?.name ?? title
            let words = ((error as? CatalogError) ?? .unavailable(String(describing: error))).explained(source: name)
            if isFirst { failure = words } else { moreFailed = true }
        }
        loaded = true
    }
}
