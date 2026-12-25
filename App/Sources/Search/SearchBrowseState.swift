// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import PrinterKit
import ProjectFormat

/// What Search's Browse page lists besides categories and help: the sites with their sign-in
/// state, the library's counts, and the printer. Read from the app's stores by `live(…)`;
/// tests and previews build it by hand.
struct SearchBrowseState {
    /// A site this build can reach (`DiscoverSites`), signed in or not.
    struct Site: Identifiable, Hashable {
        var id: CatalogSourceID
        var name: String
        var signedIn: Bool
    }

    /// The selected printer, when one is set up (D-36: none means the section stays out).
    struct Printer {
        var name: String
        /// What its connection can do; `nil` until it has connected once.
        var capabilities: Set<PrinterCapability>?
        /// Its file list, when it's connected and lists files.
        var files: (@MainActor () async throws -> [RemoteFile])?
        /// Its macros, when it's connected and has them.
        var macros: (@MainActor () async throws -> [Macro])?
        /// Its past jobs, when it's connected and keeps them.
        var history: (@MainActor () async throws -> [JobRecord])?

        /// Whether to offer something: yes while the capabilities aren't known yet.
        func offers(_ capability: PrinterCapability) -> Bool { capabilities?.contains(capability) ?? true }
    }

    var sites: [Site] = []
    var library: LibraryCounts?
    var printer: Printer?

    /// No site is signed in although some are offered: the sign-in card shows.
    var needsSignIn: Bool { !sites.isEmpty && !sites.contains(where: \.signedIn) }

    @MainActor static func live(sites: DiscoverSites = .shared, projects: ProjectsStore = .shared,
                                details: [URL: ProjectDetails] = [:], printers: PrinterLibrary = .shared,
                                store: PrinterStore?) -> SearchBrowseState {
        var state = SearchBrowseState()
        state.sites = sites.sites.map { Site(id: $0.id, name: $0.name, signedIn: sites.isOn($0)) }
        if case .loaded(let library) = projects.state { state.library = LibraryCounts(library, details: details) }
        if let record = printers.selected {
            var printer = Printer(name: record.name)
            if let store, store.printerID == record.id, store.link == .connected, let connection = store.connection {
                printer.capabilities = store.capabilities
                if let lister = connection as? any FileUploading { printer.files = { try await lister.files() } }
                if let runner = connection as? any MacroRunning { printer.macros = { try await runner.macros() } }
                if let keeper = connection as? any JobHistory { printer.history = { try await keeper.history(limit: 50) } }
            }
            state.printer = printer
        }
        return state
    }
}

/// How much of each kind Library holds, for Search's *Your library* rows.
struct LibraryCounts: Hashable {
    var models: Int
    var prints: Int
    var captures: Int
    var folders: Int

    /// Models and prints are files (models to slice, sliced G-code); captures are the capture
    /// folders Create saves (`captures/<time>/` in a project); folders are the places Library
    /// reads, one until several folders land (D-12 rev 6).
    init(models: Int, prints: Int, captures: Int, folders: Int) {
        self.models = models
        self.prints = prints
        self.captures = captures
        self.folders = folders
    }

    /// `details` adds the scans with sizes and no photos, which have no file of their own to list.
    init(_ library: ProjectGroup, details: [URL: ProjectDetails] = [:], folders: Int = 1) {
        let files = library.allProjects.flatMap(\.files) + library.allLooseFiles
        models = files.count { $0.kind == .model }
        prints = files.count { $0.kind == .gcode }
        captures = Set(library.allProjects.flatMap { project in
            let withFiles = project.files.compactMap { file -> String? in
                let parts = file.folder.split(separator: "/")
                guard parts.count >= 2, parts[0] == ProjectLayout.capturesFolder else { return nil }
                return String(parts[1])
            }
            let recorded = details[project.url]?.captures.map(\.id.lastPathComponent) ?? []
            return (withFiles + recorded).map { project.url.path + "/" + $0 }
        }).count
        self.folders = folders
    }
}
