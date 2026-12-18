// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// Settings › Discover › Hidden: the models and creators the person hid from Discover and
/// Search, on this device. Swiping or Edit shows them again.
struct SettingsHiddenView: View {
    let sites: DiscoverSites

    private var isEmpty: Bool { sites.hidden.items.isEmpty && sites.hidden.creators.isEmpty }

    var body: some View {
        List {
            if !sites.hidden.creators.isEmpty {
                Section("Creators") {
                    ForEach(sites.hidden.creators) { creator in
                        LabeledContent(creator.name, value: creator.source)
                    }
                    .onDelete { offsets in
                        for key in offsets.map({ sites.hidden.creators[$0].key }) { sites.unhide(creator: key) }
                    }
                }
            }
            if !sites.hidden.items.isEmpty {
                Section("Models") {
                    ForEach(sites.hidden.items) { item in Text(item.title) }
                        .onDelete { offsets in
                            for id in offsets.map({ sites.hidden.items[$0].id }) { sites.unhide(item: id) }
                        }
                }
            }
        }
        .overlay {
            if isEmpty {
                ContentUnavailableView {
                    Label("Nothing Hidden", systemImage: "eye.slash")
                } description: {
                    Text("Hide a model or a creator from a model's ⋯ menu.")
                }
            }
        }
        .navigationTitle("Hidden")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if !isEmpty { EditButton() } }
    }
}
