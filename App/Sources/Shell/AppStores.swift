// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The app's stores, gathered once by `ForgeApp` and handed to `RootView`, which passes each
/// one on to the screens that take it (SWIFT-7): no view reaches for a `.shared` itself.
@MainActor struct AppStores {
    let keptPlates: KeptPlates
    let discover: DiscoverModel
    let sites: DiscoverSites
    let sourcesRequest: DiscoverSourcesRequest
    let projects: ProjectsStore
    let printers: PrinterLibrary
    let demo: DemoMode

    /// The stores the running app uses.
    static var live: AppStores {
        AppStores(keptPlates: .shared, discover: .shared, sites: .shared, sourcesRequest: .shared, projects: .shared,
                  printers: .shared, demo: .shared)
    }
}
