// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectStore

/// How Open Project, from Siri, Shortcuts or a Spotlight result, reaches Library's project
/// page: with the rebuilt screens on, through the router's `forge://library/project/…` link
/// (`AppLink.libraryProject`); with them off, through `AppRouter.show(project:)` as before.
enum ProjectRoute: Equatable {
    /// The rebuilt screens' link to the project's page.
    case link(AppLink)
    /// Library's project page, as before the rebuilt screens.
    case show(URL)
    /// The rebuilt screens are on and none of Library's locations holds the folder.
    case notInLibrary

    /// The route to the project folder at `url`.
    @MainActor static func to(_ url: URL, rebuilt: Bool, projects: ProjectsStore) -> ProjectRoute {
        guard rebuilt else { return .show(url) }
        guard let folder = projects.folder(of: url) else { return .notInLibrary }
        let root = LibraryFolder.path(of: folder.url)
        let path = LibraryFolder.path(of: url)
        let relative = path.dropFirst(root.count).trimmingPrefix("/")
        guard path.hasPrefix(root), !relative.isEmpty else { return .notInLibrary }
        return .link(.libraryProject(location: folder.id, path: String(relative)))
    }

    /// Opens the route; throws when there's nothing to open.
    @MainActor func open(name: String, router: AppRouter, library: PrinterLibrary, projects: ProjectsStore) throws {
        switch self {
        case .show(let url):
            router.show(project: url)
        case .link(let link):
            guard router.open(link, library: library, projects: projects) else { throw ProjectRouteError.notInLibrary(name) }
        case .notInLibrary:
            throw ProjectRouteError.notInLibrary(name)
        }
    }
}

/// Why Open Project couldn't open a project.
enum ProjectRouteError: LocalizedError, Equatable {
    /// The folder isn't in any of Library's locations: moved, or its location was removed.
    case notInLibrary(String)

    var errorDescription: String? {
        switch self {
        case .notInLibrary(let name): String(localized: "\(name) isn't in your Thingforge library any more.")
        }
    }
}
