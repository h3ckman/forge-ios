// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import GCodeKit
import ModelViewer
import ProjectFormat
import ProjectStore

/// The projects folder for the Projects tab (forge-ios#5, forge D-12): where it is, what's in
/// it, and the G-code details shown in lists. Reads only; never writes to the folder.
@MainActor @Observable
final class ProjectsStore {
    /// The app's projects folder, shared by the Projects tab and the welcome's folder step.
    static let shared = ProjectsStore()

    enum State: Equatable {
        case loading
        case loaded(ProjectGroup)
        case failed(String)
    }

    private(set) var location: ProjectLocation
    private(set) var state: State = .loading
    private(set) var isRefreshing = false

    private let bookmark = ProjectLocationBookmark()
    private var metadataCache: [URL: GCodeDocument.Metadata] = [:]

    /// The chosen folder's name as Files shows it.
    private var chosenName = ""

    init() {
        location = bookmark.resolve().map(ProjectLocation.chosenFolder) ?? .onThisDevice
        if usesChosenFolder { chosenName = FolderAccess.displayName(of: location) }
    }

    var usesChosenFolder: Bool {
        if case .chosenFolder = location { true } else { false }
    }

    /// The folder's name, or where the app's own folder shows in Files.
    var locationName: String {
        switch location {
        case .chosenFolder: chosenName
        case .onThisDevice: "On This Device › Forge"
        }
    }

    /// Reads the folder again (on appear, pull to refresh, returning to the app).
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let location = self.location
        do {
            let library = try await FolderAccess.scan(location)
            guard location == self.location else { return }  // changed while scanning
            state = .loaded(library)
            SharedImports.publish(library, root: location.url)
        } catch {
            guard location == self.location else { return }
            state = .failed(error.localizedDescription)
        }
    }

    /// Uses the folder picked in the folder picker from now on.
    func choose(_ url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            try bookmark.save(url)
        } catch {
            state = .failed("Couldn't remember that folder: \(error.localizedDescription)")
            return
        }
        switchTo(.chosenFolder(url))
        chosenName = FolderAccess.displayName(of: location)
        await refresh()
    }

    /// Goes back to the app's own folder on this device; the chosen folder is forgotten
    /// (not changed).
    func useThisDevice() async {
        bookmark.clear()
        switchTo(.onThisDevice)
        await refresh()
    }

    private func switchTo(_ location: ProjectLocation) {
        self.location = location
        metadataCache = [:]
        state = .loading
    }

    /// Whether a file is on this device (not just an iCloud placeholder).
    func isOnDevice(_ file: ProjectFile) -> Bool {
        FolderAccess.isOnDevice(file.url, in: location)
    }

    /// What the slicer wrote in a G-code file's header and footer; `nil` if unreadable, or if
    /// the file is only in iCloud and `download` is false (reading would fetch all of it).
    /// Cached for the session.
    func metadata(for file: ProjectFile, download: Bool = false) async -> GCodeDocument.Metadata? {
        guard file.kind == .gcode else { return nil }
        if let cached = metadataCache[file.url] { return cached }
        if !download, !isOnDevice(file) { return nil }
        let metadata = try? await FolderAccess.read(file.url, in: location) { url in
            try GCodeDocument.metadata(contentsOf: url)
        }
        if let metadata { metadataCache[file.url] = metadata }
        return metadata
    }

    /// Reads a model file for the Workspace (coordinated, so iCloud downloads it first).
    func models(in file: ProjectFile) async throws -> [ImportedObject] {
        try await FolderAccess.read(file.url, in: location) { url in
            try MeshImport.read(contentsOf: url)
        }
    }
}
