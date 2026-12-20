// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import CatalogKit
import Foundation
import ModelViewer
import Observation
import ProjectFormat

/// Where the system sends the person into Forge: a Live Activity or notification tap
/// (`forge://printer`), a Spotlight or Shortcuts result (a project, a printer), and Slice a
/// File. `RootView` and the tabs follow it.
@MainActor @Observable
final class AppRouter {
    static let shared = AppRouter()

    var tab: RootView.Section = .discover
    /// A project folder to show in Library.
    var project: URL?
    /// What Library shows: set by the iPad sidebar, Search's *Your library* and Spotlight;
    /// Library reads it and clears it when the person picks something else. Setting it
    /// switches to Library unless Library (or one of its sidebar rows) already shows.
    var libraryFilter: LibraryFilter? {
        didSet { if libraryFilter != nil, !tab.isLibrary { tab = .projects } }
    }
    /// A query for Search: another tab's *Search everywhere for "…"* sets it and Search fills
    /// its field with it, then clears it. Setting it switches to Search.
    var searchQuery: String? {
        didSet { if searchQuery != nil { tab = .search } }
    }
    /// A model to open in a new Workspace.
    var sliceFile: URL?
    /// A G-code file opened from Files, shown in the G-code viewer.
    var gcodeFile: OpenedGCode?
    /// Create's camera to open, on this goal: the Action button's Open the Camera and
    /// `forge://create/camera`. Create's home presents it and clears it.
    var createCamera: CameraGoal?
    /// A page for Library's root to push, from a link: a folder or project page, or a file's
    /// model page. Library opens it and clears it.
    var libraryLink: LibraryLink?
    /// A catalog model's page to open on Discover, from a link: `RootView` fetches the model,
    /// pushes its page and clears it.
    var modelLink: CatalogItem.ID?
    /// Settings to open from a link: `RootView` presents it and clears it.
    var settingsLink: SettingsLink?

    /// What Library's root pushes for a link.
    enum LibraryLink: Hashable {
        case page(LibraryPage)
        case modelPage(ModelPageRoute)
    }

    /// Settings, at `page` or its root.
    struct SettingsLink: Hashable {
        var page: SettingsRoute?
    }

    /// Handles a `forge://` link (`AppLink`) or a file. With the rebuilt screens off, only
    /// `forge://printer`, `forge://projects` and `forge://create/camera`, as before them.
    /// Returns false for anything it doesn't handle.
    @discardableResult
    func open(_ url: URL, rebuilt: Bool = OverhaulSwitch.rebuilt.isOn, library: PrinterLibrary = .shared,
              projects: ProjectsStore = .shared) -> Bool {
        if url.isFileURL { return openFile(url) }
        guard url.scheme == AppLink.scheme else { return false }
        guard rebuilt else {
            switch url.host() {
            case "printer": tab = .printer
            case "projects": tab = .projects
            case "create" where url.path() == "/camera": openCreateCamera(.part)
            default: return false
            }
            return true
        }
        guard let link = AppLink(url) else { return false }
        return open(link, library: library, projects: projects)
    }

    /// Opens what `link` names. A link into Library whose location isn't one of Library's
    /// folders, or a file that isn't a model or G-code, opens nothing.
    func open(_ link: AppLink, library: PrinterLibrary, projects: ProjectsStore) -> Bool {
        switch link {
        case .printerTab: tab = .printer
        case .printer(let id): showPrinter(id, library: library)
        case .projects: tab = .projects
        case .createCamera: openCreateCamera(.part)
        case .libraryProject(let location, let path):
            guard let url = Self.url(of: path, in: location, projects: projects) else { return false }
            show(project: url)
        case .libraryFolder(let location, nil):
            guard projects.folders.contains(where: { $0.id == location }) else { return false }
            showLibrary(.folder(location))
        case .libraryFolder(let location, let path?):
            guard let url = Self.url(of: path, in: location, projects: projects) else { return false }
            tab = .projects
            libraryLink = .page(.folder(url))
        case .libraryFile(let location, let path):
            guard let url = Self.url(of: path, in: location, projects: projects),
                  let kind = ProjectFile.kind(forName: url.lastPathComponent) else { return false }
            tab = .projects
            libraryLink = .modelPage(.file(ProjectFile(url: url, kind: kind, folder: "", size: nil, modified: nil)))
        case .model(let id):
            tab = .discover
            modelLink = id
        case .settings(let page):
            settingsLink = SettingsLink(page: page)
        }
        return true
    }

    /// `path` inside the Library location `location`, or nil when Library has no such location.
    private static func url(of path: String, in location: LibraryFolderID, projects: ProjectsStore) -> URL? {
        guard let folder = projects.folders.first(where: { $0.id == location }) else { return nil }
        return folder.url.appending(path: path)
    }

    /// A file another app hands to Thingforge (Files, Mail, AirDrop), opened in place: STL, 3MF and
    /// OBJ on a new plate, G-code in the G-code viewer. Nothing is copied or moved (D-12).
    func openFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if ["gcode", "gco", "g"].contains(ext) {
            gcodeFile = OpenedGCode(url: url)
        } else if MeshImport.supportedExtensions.contains(ext) {
            gcodeFile = nil
            sliceFile = url
        } else {
            return false
        }
        return true
    }

    /// Switches to Create and opens its camera on `goal`.
    func openCreateCamera(_ goal: CameraGoal) {
        tab = .create
        createCamera = goal
    }

    func show(project url: URL) {
        tab = .projects
        project = url
    }

    func showPrinter(_ id: UUID?, library: PrinterLibrary = .shared) {
        if let id, library.records.contains(where: { $0.id == id }) { library.select(id) }
        tab = .printer
    }

    func slice(_ file: URL) {
        sliceFile = file
    }

    /// Opens Search with `query` filled in.
    func search(_ query: String) {
        searchQuery = query
    }

    /// Opens Library showing `filter`.
    func showLibrary(_ filter: LibraryFilter = .all) {
        libraryFilter = filter
    }
}

/// The identity of one of Library's folders (`ProjectsStore.folders`, D-12 rev 6).
typealias LibraryFolderID = UUID

/// What Library shows: its sections, as the iPad sidebar and Search's *Your library* list them.
enum LibraryFilter: Hashable, Sendable {
    case all
    case models
    case prints
    case captures
    /// One folder's projects.
    case folder(LibraryFolderID)
}
