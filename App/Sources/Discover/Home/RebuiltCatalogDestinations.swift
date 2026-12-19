// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

extension View {
    /// The rebuilt catalog's pages, for a stack that pushes `CatalogRoute` (Discover's and
    /// Search's): the model page, a source's list, a shelf's models and a category. A model's
    /// page and a category's zoom out of the card or tile that opened them, which are zoom
    /// sources under their route in `zoom`; See All's lists push.
    func rebuiltCatalogDestinations(model: DiscoverModel, zoom: Namespace.ID, projects: ProjectsStore = .shared,
                                    sites: DiscoverSites = .shared, sourcesRequest: DiscoverSourcesRequest = .shared) -> some View {
        navigationDestination(for: CatalogRoute.self) { route in
            switch route {
            case .item(let item):
                ModelPageView(route: .catalog(item), discover: model, projects: projects, sites: sites)
                    .zoomTransition(from: route, in: zoom)
            case .list(let title, let source, let query):
                CatalogListPageView(title: title, source: source, query: query, model: model, sites: sites, zoom: zoom)
            case .shelf(let title, let items):
                CatalogShelfPageView(title: title, items: items, model: model, sites: sites, zoom: zoom)
            case .category(let category):
                CategoryPageView(category: category, model: model, sites: sites, sourcesRequest: sourcesRequest, zoom: zoom)
                    .zoomTransition(from: route, in: zoom)
            }
        }
    }
}
