// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectStore

// Stands in for session A1's storage interface (docs/plans/navigation-build.md, "Interfaces
// between sessions": several folders and one save location, forge D-12 rev 6) on top of
// today's single location. Delete this file when A1's `ProjectsStore` lands.

/// A folder Library reads: the app's own folder or one the person added.
struct LibraryFolder: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    let isAppFolder: Bool
    let isSaveLocation: Bool
}

extension ProjectsStore {
    var folders: [LibraryFolder] {
        switch location {
        case .chosenFolder(let url):
            [LibraryFolder(url: url, name: locationName, isAppFolder: false, isSaveLocation: true)]
        case .onThisDevice(let url):
            [LibraryFolder(url: url, name: showsSamples ? locationName : String(localized: "Thingforge"),
                           isAppFolder: true, isSaveLocation: true)]
        }
    }

    var saveLocation: ProjectLocation { location }

    /// The location whose security scope covers `url` (a project, a file).
    func location(of url: URL) -> ProjectLocation { location }

    func addFolder(_ url: URL, saveHere: Bool) async {
        await choose(url)
    }

    func setSaveLocation(_ id: LibraryFolder.ID) {
        guard let folder = folders.first(where: { $0.id == id }), !folder.isSaveLocation else { return }
        if folder.isAppFolder { Task { await useThisDevice() } }
    }
}
