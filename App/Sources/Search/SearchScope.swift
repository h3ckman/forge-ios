// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit

/// Which sources a search asks: all of them, Thingforge's own, or one signed-in site. The
/// scope bar offers it only while a site is signed in.
enum SearchScope: Hashable {
    case all, thingforge
    case site(CatalogSourceID)

    func includes(_ source: CatalogSource) -> Bool {
        switch self {
        case .all: true
        case .thingforge: source.kind != .site
        case .site(let id): source.id == id
        }
    }
}
