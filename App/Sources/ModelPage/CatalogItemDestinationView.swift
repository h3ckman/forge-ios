// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import SwiftUI

/// A catalog model's page from Discover and Search.
struct CatalogItemDestinationView: View {
    let item: CatalogItem
    let model: DiscoverModel
    let projects: ProjectsStore
    let sites: DiscoverSites

    var body: some View {
        ModelPageView(route: .catalog(item), discover: model, projects: projects, sites: sites)
    }
}
