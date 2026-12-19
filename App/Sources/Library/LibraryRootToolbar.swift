// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The tab root's trailing toolbar (Alex, 2026-12-18): Sort & View and + as one glass group,
/// then Settings in a glass circle of its own, last, where Apple's apps put the account
/// circle. Select is the page's, leading.
struct LibraryRootToolbar<ViewOptions: View>: ToolbarContent {
    let actions: LibraryRootActions
    @ViewBuilder let viewOptions: ViewOptions

    var body: some ToolbarContent {
        // Two items side by side share one glass group; the spacer below sets Settings apart.
        ToolbarItem(placement: .topBarTrailing) { viewOptions }
        ToolbarItem(placement: .topBarTrailing) {
            LibraryAddMenuView(newPlate: actions.newPlate, importModel: actions.importModel, addFolder: actions.addFolder,
                               findModel: actions.findModel)
        }
        if let settings = actions.settings {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button("Settings", systemImage: "gearshape", action: settings)
                    .accessibilityIdentifier("library.settings")
            }
        }
    }
}
