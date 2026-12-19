// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Under a search's results: widen it to all of Library (below the root), or to everything in
/// Search.
struct LibrarySearchFooterView: View {
    /// Search All of Library, on a page below the root that isn't searching all of it yet.
    let searchAllOfLibrary: (() -> Void)?
    let searchEverywhere: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if let searchAllOfLibrary {
                Button("Search All of Library", systemImage: "books.vertical", action: searchAllOfLibrary)
                    .accessibilityIdentifier("library.search.all-library")
            }
            Button("Search Everywhere", systemImage: "magnifyingglass", action: searchEverywhere)
                .accessibilityIdentifier("library.search.everywhere")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
#Preview("Search footer · compact") { LibrarySearchFooterView(searchAllOfLibrary: {}, searchEverywhere: {}).padding() }
#Preview("Search footer · AX5") {
    LibrarySearchFooterView(searchAllOfLibrary: nil, searchEverywhere: {}).padding().dynamicTypeSize(.accessibility5)
}
#endif
