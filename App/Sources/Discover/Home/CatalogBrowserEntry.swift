// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit

/// A catalog model in a `CollectionBrowser`, identified by the route it opens, so the browser's
/// zoom source and the model page's zoom transition share one id with the home's `CardLink`s.
struct CatalogBrowserEntry: Identifiable, Hashable {
    let item: CatalogItem
    var id: CatalogRoute { .item(item) }

    /// Cards laid out while a list loads, which print themselves in (UI-47).
    static let placeholders: [CatalogBrowserEntry] = (0..<6).map { index in
        CatalogBrowserEntry(item: CatalogItem(id: .init(source: .featured, key: "placeholder-\(index)"), title: "Placeholder model",
                                              creator: CatalogCreator(name: "A maker"),
                                              license: CatalogLicense(id: "CC-BY-4.0", name: "CC BY 4.0")))
    }
}
