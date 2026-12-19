// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import SwiftUI

/// A catalog card's context menu: Save or Unsave, Share its page, and for another site's model
/// Hide This Model (on this device; Settings › Hidden undoes it).
struct CatalogCardMenuView: View {
    let item: CatalogItem
    let model: DiscoverModel
    let sites: DiscoverSites

    var body: some View {
        let saved = model.isSaved(item)
        Button {
            Task { await model.toggleSaved(item) }
        } label: {
            Label(saved ? String(localized: "Unsave", table: "Discover", comment: "Card menu: removes the model from Saved")
                  : String(localized: "Save", table: "Discover", comment: "Card menu: keeps the model in Saved"),
                  systemImage: saved ? "bookmark.slash" : "bookmark")
        }
        if let page = item.pageURL {
            ShareLink(item: page) {
                Label(String(localized: "Share", table: "Discover", comment: "Card menu: shares the model's page"),
                      systemImage: "square.and.arrow.up")
            }
        }
        if model.source(item.source)?.kind == .site {
            Divider()
            Button {
                sites.hide(item)
            } label: {
                Label(String(localized: "Hide This Model", table: "Discover", comment: "Card menu: hides a site's model on this device"),
                      systemImage: "eye.slash")
            }
        }
    }
}
