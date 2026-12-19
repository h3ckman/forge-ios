// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// A page pushed on Library's stack, read from the store each time so a re-read updates it: a
/// folder or a kind is a browser; a project is today's project page until L2. A folder or a
/// project zooms out of the card it was opened from.
struct LibraryDestinationView: View {
    let page: LibraryPage
    let keptPlates: KeptPlates
    @Binding var path: NavigationPath
    @Binding var info: LibraryItem?
    let zoom: Namespace.ID
    @Environment(ProjectsStore.self) private var store

    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .zoomTransition(from: zoomID, in: zoom)
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .folder(let url):
            if let group = store.group(at: url) {
                LibraryBrowserView(library: group, key: LibraryFolder.path(of: url), title: Text(folderName(url)), wholeLibrary: merged,
                                   keptPlates: keptPlates, path: $path, info: $info, zoom: zoom)
            } else {
                LibraryMissingView(store: store).navigationTitle(Text(url.lastPathComponent))
            }
        case .project(let url):
            if let project = store.project(at: url) {
                ProjectDetailView(project: project, store: store).navigationTitle(Text(url.lastPathComponent))
            } else {
                LibraryMissingView(store: store, title: "This Project Isn't in Library").navigationTitle(Text(url.lastPathComponent))
            }
        case .kind(let scope):
            if let merged {
                LibraryBrowserView(library: merged, key: "", title: Text(scope.libraryTitle), fixedScope: scope,
                                   keptPlates: keptPlates, path: $path, info: $info, zoom: zoom)
            } else {
                LibraryMissingView(store: store).navigationTitle(Text(scope.libraryTitle))
            }
        }
    }

    private var zoomID: URL? {
        switch page {
        case .folder(let url), .project(let url): url
        case .kind: nil
        }
    }

    private var merged: ProjectGroup? {
        if case .loaded(let library) = store.state { library } else { nil }
    }

    /// A location's name as Files shows it, else the folder's own.
    private func folderName(_ url: URL) -> String {
        store.folders.first { LibraryFolder.path(of: $0.url) == LibraryFolder.path(of: url) }?.name ?? url.lastPathComponent
    }
}
