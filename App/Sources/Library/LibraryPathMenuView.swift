// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import ProjectStore
import SwiftUI

/// A folder page's title menu, as Files grows one from the title: the folder as its header
/// ("Folder · 12 items"), the folders above it nearest first, then Library; Get Info and Show
/// in Files below a divider. Choosing a folder above rebuilds the stack down to it, so Back
/// walks up the folders as it does in Files.
///
/// App-side until ForgeUI has it (kit gap): `kit.nested-menus` has a title menu, not a path.
struct LibraryPathMenuView: View {
    let group: ProjectGroup
    /// The folder's name as Files shows it (a location's own name).
    let name: String
    let store: ProjectsStore
    @Binding var path: NavigationPath
    let getInfo: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        let parents = store.parents(of: group.url)
        Button {} label: {
            Label {
                Text(name)
                Text("Folder · ^[\(count) item](inflect: true)", tableName: "Library", comment: "A folder page's title menu: under the folder's name")
            } icon: {
                Image(systemName: "folder")
            }
        }
        .disabled(true)
        ForEach(Array(parents.enumerated()).reversed(), id: \.element.url) { index, parent in
            Button {
                jump(to: index, in: parents)
            } label: {
                Label { Text(self.name(of: parent)) } icon: { Image(systemName: "folder") }
            }
        }
        Button {
            path = NavigationPath()
        } label: {
            Label { Text("Library", tableName: "Library", comment: "A folder page's title menu: back to Library's root") } icon: {
                Image(systemName: "books.vertical")
            }
        }
        Divider()
        Button(action: getInfo) {
            Label { Text("Get Info", tableName: "Library", comment: "A folder page's title menu: the folder's info") } icon: { Image(systemName: "info.circle") }
        }
        if let url = FilesApp.url(showing: group.url) {
            Button {
                openURL(url)
            } label: {
                Label { Text("Show in Files", tableName: "Library", comment: "A folder page's title menu: opens the Files app at the folder") } icon: {
                    Image(systemName: "arrow.up.forward.app")
                }
            }
        }
    }

    private var count: Int { group.groups.count + group.projects.count + group.files.count }

    private func name(of group: ProjectGroup) -> String {
        store.folders.first { LibraryFolder.path(of: $0.url) == LibraryFolder.path(of: group.url) }?.name ?? group.name
    }

    /// The stack down to the folder above: each folder from below the root to it. With one
    /// location the root is that location's contents, so the location has no page of its own.
    private func jump(to index: Int, in parents: [ProjectGroup]) {
        let first = store.folders.count > 1 ? 0 : 1
        guard index >= first else {
            path = NavigationPath()
            return
        }
        path = NavigationPath(parents[first...index].map { LibraryPage.folder($0.url) })
    }
}
