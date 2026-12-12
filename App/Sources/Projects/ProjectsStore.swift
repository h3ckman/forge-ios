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
    /// A read is under way (the first, or one that will replace the list when it's done).
    private(set) var isRefreshing = false
    /// Top-level folders still being read, while the list fills in.
    private(set) var unreadFolders: [String] = []
    /// Why the last read stopped short, for a note under the list.
    private(set) var notice: String?

    /// How long a read may take before it stops and says what it couldn't read. Folders in
    /// iCloud are listed by the network the first time, and a listing can't be interrupted.
    static let readTimeout: Duration = .seconds(30)

    private let bookmark = ProjectLocationBookmark()
    private var metadataCache: [URL: GCodeDocument.Metadata] = [:]
    private var reading: Task<Void, Never>?
    private var generation = 0

    /// The chosen folder's name as Files shows it.
    private var chosenName = ""

    init() {
        location = DemoMode.shared.isOn ? Self.samples : bookmark.resolve().map(ProjectLocation.chosenFolder) ?? .onThisDevice
        if case .chosenFolder(let url) = location { chosenName = url.lastPathComponent }
    }

    /// Demo mode's sample projects (`DemoContent`).
    private static var samples: ProjectLocation { .onThisDevice(DemoContent.folder) }

    var showsSamples: Bool { location == Self.samples }

    /// Shows demo mode's sample projects instead of the person's folder, or goes back to it.
    func showSamples(_ on: Bool) {
        let target = on ? Self.samples : bookmark.resolve().map(ProjectLocation.chosenFolder) ?? .onThisDevice
        guard target != location else { return }
        switchTo(target)
        if case .chosenFolder(let url) = target { chosenName = url.lastPathComponent }
        Task { await refresh(force: true) }
    }

    var usesChosenFolder: Bool {
        if case .chosenFolder = location { true } else { false }
    }

    /// The folder's name, or where the app's own folder shows in Files.
    var locationName: String {
        switch location {
        case .chosenFolder: chosenName
        case .onThisDevice where showsSamples: String(localized: "Sample projects (demo mode)")
        case .onThisDevice: String(localized: "On This Device › Thingforge")
        }
    }

    /// Reads the folder (on appear, returning to the app, Spotlight). Joins a read already
    /// under way; `force` (Read Again, pull to refresh) stops it and starts over.
    func refresh(force: Bool = false) async {
        if let reading, !force {
            await reading.value
            return
        }
        reading?.cancel()
        generation += 1
        let generation = generation
        let task = Task { await read(location, generation: generation) }
        reading = task
        await task.value
        if self.generation == generation { reading = nil }
    }

    /// Reads `location`, showing projects as each top-level folder is read when there's no
    /// list yet; a re-read replaces the list when it's done. Stops after `readTimeout`.
    private func read(_ location: ProjectLocation, generation: Int) async {
        func current() -> Bool { generation == self.generation && location == self.location }
        isRefreshing = true
        notice = nil
        if case .chosenFolder = location {
            Task {
                let name = await Task.detached { FolderAccess.displayName(of: location) }.value
                if location == self.location { chosenName = name }
            }
        }
        let progressive = if case .loaded = state { false } else { true }
        if !progressive { unreadFolders = [] }
        let reader = Task { () -> (last: FolderAccess.ScanUpdate?, failure: (any Error)?) in
            var last: FolderAccess.ScanUpdate?
            do {
                for try await update in FolderAccess.updates(location) {
                    guard current() else { break }
                    last = update
                    if progressive {
                        state = .loaded(update.library)
                        unreadFolders = update.unread
                    }
                }
                return (last, nil)
            } catch {
                return (last, error)
            }
        }
        let timer = Task {
            try? await Task.sleep(for: Self.readTimeout)
            reader.cancel()
        }
        let (last, failure) = await withTaskCancellationHandler { await reader.value } onCancel: { reader.cancel() }
        timer.cancel()
        guard current() else { return }
        isRefreshing = false
        unreadFolders = []
        if let failure {
            state = .failed(failure.localizedDescription)
        } else if let last, last.isComplete {
            state = .loaded(last.library)
            if !last.incomplete.isEmpty {
                notice = String(localized: "Some folders are nested too deeply to read in full: \(last.incomplete.formatted(.list(type: .and))).")
            }
            SharedImports.publish(last.library, root: location.url)
        } else if let last {
            if progressive { state = .loaded(last.library) }
            notice = String(localized: "Stopped after \(Self.readTimeout.formatted(.units(allowed: [.seconds], width: .wide))): iCloud hasn't listed \(last.unread.formatted(.list(type: .and))) yet. Open the folder in the Files app to fetch it, then choose Read Again.")
        } else {
            state = .failed(String(localized: "iCloud didn't list “\(locationName)” within \(Self.readTimeout.formatted(.units(allowed: [.seconds], width: .wide))). Check that you're online, open the folder once in the Files app, then choose Read Again."))
        }
    }

    /// Uses the folder picked in the folder picker from now on, and starts reading it.
    func choose(_ url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            try bookmark.save(url)
        } catch {
            state = .failed(String(localized: "Couldn't remember that folder: \(error.localizedDescription)"))
            return
        }
        switchTo(.chosenFolder(url))
        chosenName = url.lastPathComponent
        Task { await refresh(force: true) }
    }

    /// Goes back to the app's own folder on this device; the chosen folder is forgotten
    /// (not changed).
    func useThisDevice() async {
        bookmark.clear()
        switchTo(.onThisDevice)
        await refresh(force: true)
    }

    private func switchTo(_ location: ProjectLocation) {
        self.location = location
        metadataCache = [:]
        state = .loading
        unreadFolders = []
        notice = nil
    }

    /// Whether a file is on this device (not just an iCloud placeholder), asked of the file
    /// system; `file.isInCloudOnly` is the same answer from when the folder was read.
    func isOnDevice(_ file: ProjectFile) -> Bool {
        FolderAccess.isOnDevice(file.url, in: location)
    }

    /// What the slicer wrote in a G-code file's header and footer; `nil` if unreadable, or if
    /// the file is only in iCloud and `download` is false (reading would fetch all of it).
    /// Cached for the session.
    func metadata(for file: ProjectFile, download: Bool = false) async -> GCodeDocument.Metadata? {
        guard file.kind == .gcode else { return nil }
        if let cached = metadataCache[file.url] { return cached }
        if !download {
            guard !file.isInCloudOnly else { return nil }
            let location = location
            guard await Task.detached(operation: { FolderAccess.isOnDevice(file.url, in: location) }).value else { return nil }
        }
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
