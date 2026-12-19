// SPDX-License-Identifier: AGPL-3.0-only
import ProjectStore
import SwiftUI

/// The root's title menu: where new projects save, every folder Library reads with where it
/// is, then Add a Folder… and Show in Files. The page owns the choice and syncs it with the
/// store, since a menu's content only exists while it's open.
struct LibrarySaveLocationMenuView: View {
    let store: ProjectsStore
    @Binding var saveFolderID: LibraryFolder.ID?
    let addFolder: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        Picker(selection: $saveFolderID) {
            ForEach(store.folders) { folder in
                Label {
                    Text(folder.name)
                    Text(folder.place)
                } icon: {
                    Image(systemName: folder.isAppFolder ? "iphone" : "folder")
                }
                .tag(Optional(folder.id))
            }
        } label: {
            Text("Save New Projects To")
        }
        .pickerStyle(.inline)
        Section {
            Button("Add a Folder…", systemImage: "folder.badge.plus", action: addFolder)
            if let url = FilesApp.url(showing: store.saveFolder.url) {
                Button("Show in Files", systemImage: "arrow.up.forward.app") { openURL(url) }
            }
        }
    }
}
