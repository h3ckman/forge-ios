// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Discover's sources as a sheet: Settings' own Sources page (sign in and out, the sign-in card
/// again, Browse in Safari) in a stack of its own, titled inline with an X leading (UI-16).
struct DiscoverSourcesSheetView: View {
    let sites: DiscoverSites
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SettingsDiscoverSourcesView(sites: sites)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                            .accessibilityIdentifier("sources.close")
                    }
                }
        }
    }
}
