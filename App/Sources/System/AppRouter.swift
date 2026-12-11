// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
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

    /// Handles `forge://printer` and `forge://projects`. Returns false for anything else.
    @discardableResult
    func open(_ url: URL) -> Bool {
        guard url.scheme == "forge" else { return false }
        switch url.host() {
        case "printer": tab = .printer
        case "projects": tab = .projects
        default: return false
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
