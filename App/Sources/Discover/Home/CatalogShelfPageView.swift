// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// See All for a shelf drawn from several sources (Discover's Featured): the models it was
/// given, as a grid of cards.
struct CatalogShelfPageView: View {
    let title: String
    let items: [CatalogItem]
    let model: DiscoverModel
    let sites: DiscoverSites
    let zoom: Namespace.ID
    @State private var selection: Set<CatalogRoute> = []

    var body: some View {
        ContentStateView(items.isEmpty ? .empty(ContentMessage(Text("Nothing Here Yet", tableName: "Discover", comment: "A list is empty: title"),
                                                               systemImage: "square.grid.2x2")) : .content) {
            CollectionBrowser(items.map(CatalogBrowserEntry.init), layout: .grid, selection: $selection, isSelecting: false,
                              minimumWidth: CardSize.regular.minimumWidth, zoom: zoom, route: \.id) { entry in
                CatalogModelCardView(item: entry.item, model: model)
            } row: { entry in
                MediaRow(Text(verbatim: entry.item.title), subtitle: entry.item.creator.map { Text(verbatim: $0.name) }) {
                    CatalogArtwork(item: entry.item, model: model, aspect: 1)
                }
            } menu: { entry in
                CatalogCardMenuView(item: entry.item, model: model, sites: sites)
            } preview: { entry in
                CatalogModelCardView(item: entry.item, model: model).frame(width: CardSize.large.minimumWidth * 1.4)
            }
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
