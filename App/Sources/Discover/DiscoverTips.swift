// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI
import TipKit

/// The tour's first tip, on Discover once the welcome has closed.
struct TourStartTip: Tip {
    var id: String { "tour.start" }
    var title: Text { Text("Each tab works on its own") }
    var message: Text? { Text("Find models here, make your own in Create, keep them in Library. None needs the others.") }
    var image: Image? { Image(systemName: "square.grid.2x2") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Welcome.$seen) { $0 }]
    }
}

/// The invitation to sign in to other sites, near the top of Discover and Search while sites
/// can be reached and none is signed in. Settings › Discover › Sources brings it back once
/// closed (forge D-33 update, D-59).
struct DiscoverSignInTip: Tip {
    @Parameter(.transient) static var needsSignIn: Bool = false

    var id: String { "discover.signIn" }
    var title: Text { Text("See models from MyMiniFactory and Thingiverse") }
    var message: Text? { Text("Sign in to each site to browse and search it here. Optional.") }
    var image: Image? { Image(systemName: "person.crop.circle.badge.plus") }
    var actions: [Action] { [Action(id: "signIn", title: String(localized: "Sign In"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.$needsSignIn) { $0 }]
    }

    /// Follows the sites: sites are offered and none is signed in.
    @MainActor static func update(sites: DiscoverSites = .shared) {
        let needs = !sites.sites.isEmpty && sites.on.isEmpty
        if needsSignIn != needs { needsSignIn = needs }
    }
}
