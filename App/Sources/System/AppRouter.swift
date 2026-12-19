// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ModelViewer
import Observation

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
    /// A G-code file opened from Files, shown in the toolpath viewer.
    var gcodeFile: OpenedGCode?
    /// Create's camera to open, on this goal: the Action button's Open the Camera and
    /// `forge://create/camera`. Create's home presents it and clears it.
    var createCamera: CameraGoal?

    /// Handles `forge://printer`, `forge://projects` and `forge://create/camera`. Returns false
    /// for anything else.
    @discardableResult
    func open(_ url: URL) -> Bool {
        if url.isFileURL { return openFile(url) }
        guard url.scheme == "forge" else { return false }
        switch url.host() {
        case "printer": tab = .printer
        case "projects": tab = .projects
        case "create" where url.path() == "/camera": openCreateCamera(.part)
        default: return false
        }
        return true
    }

    /// A file from Files or another app ("Open in Forge"), opened in place: models on a new
    /// plate, G-code in the toolpath viewer. Nothing is copied or moved (D-12).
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
