// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// See all: one source's items as a grid, with more pages as you scroll.
struct CatalogListView: View {
    let title: String
    let source: CatalogSourceID
    let query: CatalogQuery
    let model: DiscoverModel
    @State private var items: [CatalogItem] = []
    @State private var next: CatalogCursor?
    @State private var loaded = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            CatalogGrid(items: items, model: model) { item in
                if item == items.last, next != nil { Task { await loadMore() } }
            }
            .padding(Tokens.Spacing.l)
        }
        .overlay {
            if !loaded {
                ProgressView()
            } else if items.isEmpty {
                if source == .saved {
                    ContentUnavailableView("Nothing saved yet", systemImage: "bookmark",
                                           description: Text("Tap \(Image(systemName: "bookmark")) on any model to keep it here. Saved models stay on this device."))
                } else {
                    ContentUnavailableView("Nothing here yet", systemImage: "square.grid.2x2", description: error.map(Text.init))
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await loadMore() } }
    }

    private func loadMore() async {
        guard let provider = model.catalog.provider(for: source) else { loaded = true; return }
        do {
            let page = try await provider.items(matching: query, after: next)
            items += page.items.filter(model.catalog.search.filter.allows)
            next = page.next
        } catch {
            self.error = String(describing: error)
            next = nil
        }
        loaded = true
    }
}

/// A category across every source that has it, grouped by source.
struct CatalogCategoryView: View {
    let category: CatalogCategory
    let model: DiscoverModel
    @State private var results: FederatedSearch.Results?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                ForEach(results?.groups ?? []) { group in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                        Text(group.source.name).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        CatalogGrid(items: group.items, model: model)
                    }
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .overlay {
            if results == nil { ProgressView() }
            else if results?.groups.isEmpty == true {
                ContentUnavailableView("Nothing here yet", systemImage: CategoryStyle.symbol(category.id),
                                       description: Text("Models from connected sites will show here too."))
            }
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard results == nil else { return }
            var all = await model.catalog.search.search(CatalogQuery(category: category.id, pageSize: 60))
            all.groups.removeAll { [.saved, .recent].contains($0.id) }
            results = all
        }
    }
}

/// Cards in an adaptive grid: two across on iPhone, more as the window widens.
struct CatalogGrid: View {
    let items: [CatalogItem]
    let model: DiscoverModel
    var onAppear: (CatalogItem) -> Void = { _ in }
    @Environment(\.workspaceLayout) private var layout

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: layout == .compact ? 150 : 190), spacing: Tokens.Spacing.l, alignment: .top)],
                  alignment: .leading, spacing: Tokens.Spacing.xl) {
            ForEach(items) { item in
                NavigationLink(value: CatalogRoute.item(item)) { CatalogCard(item: item, model: model) }
                    .buttonStyle(.plain)
                    .onAppear { onAppear(item) }
            }
        }
    }
}
