// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The kinds as the search's scopes while searching, as the chips are otherwise. A kind's page
/// has none: its kind never changes, so the branch never flips for a page.
struct LibrarySearchScopes: ViewModifier {
    @Binding var scope: LibraryScope
    let shows: Bool

    func body(content: Content) -> some View {
        if shows {
            content.searchScopes($scope, activation: .onSearchPresentation) {
                ForEach(LibraryScope.allCases) { Text($0.libraryTitle).tag($0) }
            }
        } else {
            content
        }
    }
}
