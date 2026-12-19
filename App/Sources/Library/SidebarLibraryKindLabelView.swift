// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A kind in the iPad sidebar under Library, in the glossary's words: Models · G-code · Scans.
struct SidebarLibraryKindLabelView: View {
    let scope: LibraryScope

    var body: some View {
        Label {
            Text(scope.libraryTitle)
        } icon: {
            Image(systemName: scope.systemImage)
        }
    }
}
