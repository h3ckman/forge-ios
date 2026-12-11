// SPDX-License-Identifier: AGPL-3.0-only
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
    /// A project folder to show in the Projects tab.
    var project: URL?
    /// A model to open in a new Workspace.
    var sliceFile: URL?
    /// A G-code file opened from Files, shown in the toolpath viewer.
    var gcodeFile: OpenedGCode?

    /// Handles `forge://printer` and `forge://projects`. Returns false for anything else.
    @discardableResult
    func open(_ url: URL) -> Bool {
        if url.isFileURL { return openFile(url) }
        guard url.scheme == "forge" else { return false }
        switch url.host() {
        case "printer": tab = .printer
        case "projects": tab = .projects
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
}
