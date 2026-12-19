// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A page whose folder or project isn't read yet (a spinner), or is gone.
struct LibraryMissingView: View {
    let store: ProjectsStore
    var title: LocalizedStringResource = "This Folder Isn't in Library"

    var body: some View {
        if store.isRefreshing || store.state == .loading {
            ProgressView()
        } else {
            ContentUnavailableView {
                Label { Text(title) } icon: { Image(systemName: "questionmark.folder") }
            } description: {
                Text("It may have been moved or deleted.")
            }
        }
    }
}
