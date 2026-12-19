// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

extension ProjectsStore {
    /// Library's root with several folders: each one a folder (still empty while it's read).
    func locationsRoot(_ merged: ProjectGroup) -> ProjectGroup {
        let groups = locations.map { location in
            location.library ?? ProjectGroup(url: location.folder.url, name: location.folder.name, groups: [], projects: [], files: [])
        }
        return ProjectGroup(url: merged.url, name: String(localized: "Library"), groups: groups, projects: [], files: [])
    }

    /// The folders at Library's root as Files names them, with where they are and whether new
    /// projects save there.
    var locationLabels: LibraryLabels {
        var labels = LibraryLabels()
        for folder in folders {
            labels.names[folder.url] = folder.name
            labels.details[folder.url] = folder.isSaveLocation ? String(localized: "\(folder.place) · saving here") : folder.place
        }
        return labels
    }
}
