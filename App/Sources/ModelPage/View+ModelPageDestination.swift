// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// The model page, for a stack that pushes `ModelPageRoute` (Library's).
    func modelPageDestination(discover: DiscoverModel, projects: ProjectsStore, sites: DiscoverSites) -> some View {
        navigationDestination(for: ModelPageRoute.self) { route in
            ModelPageView(route: route, discover: discover, projects: projects, sites: sites)
        }
    }
}
