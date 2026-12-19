// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import SwiftUI

/// A catalog model's page from Discover and Search: the rebuilt model page with the overhaul's
/// switch on, today's page with it off.
struct CatalogItemDestinationView: View {
    let item: CatalogItem
    let model: DiscoverModel
    let projects: ProjectsStore
    let sites: DiscoverSites
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false

    var body: some View {
        if rebuilt {
            ModelPageView(route: .catalog(item), discover: model, projects: projects, sites: sites)
        } else {
            CatalogItemView(item: item, model: model)
        }
    }
}
