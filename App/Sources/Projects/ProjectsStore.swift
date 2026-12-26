// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
#if canImport(UIKit)
import UIKit
#endif
import GCodeKit
import ModelViewer
import ProjectFormat
import ProjectStore

/// The Library's folders (forge D-12 rev 6): the app's own folder, any folders the person
/// added, and which of them new projects save to; what's in them, merged; and the G-code
/// details shown in lists. Reads only; writers save through `ProjectWriter` into `saveLocation`.
@MainActor @Observable
final class ProjectsStore {
    /// The app's one store, shared by Library, Create, the share sheet, Spotlight and the guides.
    static let shared = ProjectsStore()

    enum State: Equatable {
        case loading
        case loaded(ProjectGroup)
        case failed(String)
    }

    /// The app's own folder first, then the added folders. In demo mode, only the samples.
    private(set) var folders: [LibraryFolder] = []
    /// What each folder holds, by folder, once read.
    private(set) var libraries: [LibraryFolder.ID: ProjectGroup] = [:]
    /// Every folder's projects together (one folder's own group when there's only one).
    private(set) var state: State = .loading
    /// A read is under way (the first, or one that will replace the list when it's done).
    private(set) var isRefreshing = false
    /// Top-level folders still being read, while the list fills in.
    private(set) var unreadFolders: [String] = []
    /// Why the last read stopped short, or which folders couldn't be read, for a note under the list.
    private(set) var notice: String?
    /// A project was just saved for the first time ever, on this device: time for the
    /// first-save note (`FirstSaveNoteSheetView`).
    private(set) var firstSaveNoteDue = false
    private(set) var showsSamples: Bool

    /// How long a read may take before it stops and says what it couldn't read. Folders in
    /// iCloud are listed by the network the first time, and a listing can't be interrupted.
    static let readTimeout: Duration = .seconds(30)
    static let firstSaveNoteShownKey = "library.firstSaveNoteShown"

    private let list: LibraryFolderList
    private let defaults: UserDefaults
    private var metadataCache: [URL: GCodeDocument.Metadata] = [:]
    /// The title in each slice's record, by the G-code's path, as the folders were last read.
    private var sliceTitles: [String: String] = [:]
    private var reading: Task<Void, Never>?
    private var generation = 0
    private var partial: [LibraryFolder.ID: FolderAccess.ScanUpdate] = [:]
    private var failures: [LibraryFolder.ID: String] = [:]
    @ObservationIgnored private var saveObserver: (any NSObjectProtocol)?
    @ObservationIgnored private var updateObserver: (any NSObjectProtocol)?
    @ObservationIgnored private var sliceObserver: (any NSObjectProtocol)?

    init(list: LibraryFolderList = .app, defaults: UserDefaults = .standard, samples: Bool = DemoMode.shared.isOn) {
        self.list = list
        self.defaults = defaults
        showsSamples = samples
        // Resolved here, once, so `saveLocation` is right from the start; every later read
        // resolves them again off the main thread.
        folders = samples ? [Self.samplesFolder] : list.folders()
        saveObserver = NotificationCenter.default.addObserver(forName: ProjectWriter.didCreateProject, object: nil, queue: .main) { [weak self] note in
            let root = note.userInfo?[ProjectWriter.locationKey] as? URL
            MainActor.assumeIsolated { self?.didSave(into: root) }
        }
        // A draft saved back into its project, with the model made from it, shows on it at once.
        updateObserver = NotificationCenter.default.addObserver(forName: ProjectWriter.didUpdateProject, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { _ = Task { await self?.refresh(force: true) } }
        }
        // A slice saved into a project shows on it at once.
        sliceObserver = NotificationCenter.default.addObserver(forName: SliceDestination.didSave, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { _ = Task { await self?.refresh(force: true) } }
        }
    }

    // MARK: Folders and the save location

    /// Where new projects save: the folder marked as the save location, or the app's own
    /// folder when that one can't be reached. Every writer asks for this when it saves.
    var saveLocation: ProjectLocation {
        (folders.first(where: \.isSaveLocation) ?? folders[0]).location
    }

    var saveFolder: LibraryFolder { folders.first(where: \.isSaveLocation) ?? folders[0] }

    /// Adds a folder picked in the folder picker and starts reading it; `saveHere` also makes
    /// it the save location. A folder already in the list is only marked (if `saveHere`).
    func addFolder(_ url: URL, saveHere: Bool) async {
        let list = list
        // Naming the folder and making its bookmark ask the file system, which for a folder in
        // iCloud can wait on the network: never on the main thread.
        let (name, failure) = await Task.detached { () -> (String, String?) in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let name = FolderAccess.displayName(of: .chosenFolder(url))
            do {
                try list.add(url, name: name, saveHere: saveHere)
                return (name, nil)
            } catch {
                return (name, error.localizedDescription)
            }
        }.value
        if let failure {
            notice = String(localized: "Couldn't remember “\(name)”: \(failure)")
            return
        }
        await refresh(force: true)
    }

    /// Makes `id` the folder new projects save to. Existing projects stay where they are (D-12).
    func setSaveLocation(_ id: LibraryFolder.ID) {
        try? list.setSaveLocation(id)
        relabelSaveLocation()
        if let library = libraries[id] { SharedImports.publish(library, root: saveLocation.url) }
    }

    /// Stops showing an added folder's projects; the folder and its files are untouched (D-12).
    /// If it was the save location, the app's own folder takes over.
    func removeFolder(_ id: LibraryFolder.ID) {
        guard (try? list.remove(id)) != nil else { return }
        folders.removeAll { $0.id == id }
        relabelSaveLocation()
        libraries[id] = nil
        partial[id] = nil
        failures[id] = nil
        state = .loaded(Self.merge(folders.compactMap { libraries[$0.id] }))
        Task { await refresh(force: true) }
    }

    /// The folder a project or file is in: the deepest folder that contains it.
    func folder(of url: URL) -> LibraryFolder? {
        let path = LibraryFolder.path(of: url)
        return folders
            .filter { path == LibraryFolder.path(of: $0.url) || path.hasPrefix(LibraryFolder.path(of: $0.url) + "/") }
            .max { LibraryFolder.path(of: $0.url).count < LibraryFolder.path(of: $1.url).count }
    }

    func folder(of project: Project) -> LibraryFolder? { folder(of: project.url) }

    /// The project in the folder at `url`, once Library has read it.
    func project(at url: URL) -> Project? {
        guard case .loaded(let root) = state else { return nil }
        let path = LibraryFolder.path(of: url)
        return root.allProjects.first { LibraryFolder.path(of: $0.url) == path }
    }

    /// Each folder Library reads, with what it holds once read: Library's locations.
    var locations: [(folder: LibraryFolder, library: ProjectGroup?)] {
        folders.map { ($0, libraries[$0.id]) }
    }

    /// The folder (a location, or a folder of projects inside one) at `url`, once read.
    func group(at url: URL) -> ProjectGroup? {
        let path = LibraryFolder.path(of: url)
        for library in libraries.values {
            if let found = Self.group(in: library, path: path) { return found }
        }
        return nil
    }

    private static func group(in group: ProjectGroup, path: String) -> ProjectGroup? {
        let own = LibraryFolder.path(of: group.url)
        if own == path { return group }
        guard path.hasPrefix(own + "/") else { return nil }
        for child in group.groups {
            if let found = Self.group(in: child, path: path) { return found }
        }
        return nil
    }

    /// The folders above `url` up to its location, the location first: a page's path.
    func parents(of url: URL) -> [ProjectGroup] {
        guard let folder = folder(of: url), let library = libraries[folder.id] else { return [] }
        let path = LibraryFolder.path(of: url)
        var chain: [ProjectGroup] = []
        var current: ProjectGroup? = library
        while let group = current, LibraryFolder.path(of: group.url) != path {
            chain.append(group)
            current = group.groups.first { path == LibraryFolder.path(of: $0.url) || path.hasPrefix(LibraryFolder.path(of: $0.url) + "/") }
        }
        return chain
    }

    /// How to reach a file or project: through its folder's security scope.
    func location(of url: URL) -> ProjectLocation {
        folder(of: url)?.location ?? saveLocation
    }

    /// Demo mode's sample projects (`DemoContent`), shown in place of every folder.
    private static var samplesFolder: LibraryFolder {
        LibraryFolder(id: LibraryFolder.appFolderID, url: DemoContent.folder,
                      name: String(localized: "Sample projects (demo mode)"), isAppFolder: true, isSaveLocation: true)
    }

    /// Shows demo mode's sample projects instead of the person's folders, or goes back to them.
    func showSamples(_ on: Bool) {
        guard on != showsSamples else { return }
        showsSamples = on
        folders = on ? [Self.samplesFolder] : list.folders()
        resetContents()
        Task { await refresh(force: true) }
    }

    /// Resolves the folders' bookmarks and checks each one, off the main thread (a bookmark to
    /// a folder in iCloud can take a while to resolve).
    private func resolveFolders() async {
        let list = list
        let new = showsSamples ? [Self.samplesFolder] : await Task.detached { list.folders() }.value
        if new != folders { folders = new }
    }

    /// Moves the save-location mark to the folder the list names now, without asking the
    /// file system: the app's own folder when that one can't be reached.
    private func relabelSaveLocation() {
        guard !showsSamples else { return }
        let stored = list.storedSaveID
        let saveID = folders.contains { $0.id == stored && $0.isReachable } ? stored : LibraryFolder.appFolderID
        let new = folders.map { $0.with(name: $0.name, isSaveLocation: $0.id == saveID) }
        if new != folders { folders = new }
    }

    private func resetContents() {
        metadataCache = [:]
        sliceTitles = [:]
        libraries = [:]
        state = .loading
        unreadFolders = []
        notice = nil
    }

    // MARK: Older single-folder words, for the screens that still use them

    /// The save location (where the folder picker opens).
    var location: ProjectLocation { saveLocation }

    /// The save location is an added folder, not the app's own.
    var usesChosenFolder: Bool { !saveFolder.isAppFolder }

    /// The save location's name, or where the app's own folder shows in Files.
    var locationName: String {
        saveFolder.isAppFolder && !showsSamples ? saveFolder.placeAndName : saveFolder.name
    }

    /// Adds the picked folder and makes it the save location.
    func choose(_ url: URL) async { await addFolder(url, saveHere: true) }

    // MARK: Reading

    /// Reads every folder (on appear, returning to the app, Spotlight). Joins a read already
    /// under way; `force` (Read Again, pull to refresh) stops it and starts over.
    func refresh(force: Bool = false) async {
        if let reading, !force {
            await reading.value
            return
        }
        reading?.cancel()
        generation += 1
        let generation = generation
        let task = Task {
            await resolveFolders()
            guard isCurrent(generation) else { return }
            await read(folders, generation: generation)
        }
        reading = task
        await task.value
        if self.generation == generation { reading = nil }
    }

    private func isCurrent(_ generation: Int) -> Bool { generation == self.generation }

    /// Reads `folders` side by side, showing projects as each top-level folder is read when
    /// there's no list yet; a re-read replaces the list when it's done. Stops after `readTimeout`.
    private func read(_ folders: [LibraryFolder], generation: Int) async {
        isRefreshing = true
        notice = nil
        partial = [:]
        failures = [:]
        let reachable = folders.filter(\.isReachable)
        let progressive = if case .loaded = state { false } else { true }
        if !progressive { unreadFolders = [] }
        let reader = Task { @MainActor in
            await withTaskGroup(of: Void.self) { group in
                for folder in reachable {
                    group.addTask { await self.read(folder, of: reachable, generation: generation, progressive: progressive) }
                }
            }
        }
        let timer = Task {
            try? await Task.sleep(for: Self.readTimeout)
            reader.cancel()
        }
        await withTaskCancellationHandler { await reader.value } onCancel: { reader.cancel() }
        timer.cancel()
        guard isCurrent(generation) else { return }
        isRefreshing = false
        unreadFolders = []
        finish(folders, progressive: progressive)
        updateNames(of: reachable)
    }

    private func read(_ folder: LibraryFolder, of all: [LibraryFolder], generation: Int, progressive: Bool) async {
        do {
            var titled: Set<String> = []
            for try await update in FolderAccess.updates(folder.location) {
                let titles = await Self.sliceTitles(in: update.library, at: folder.location, except: titled)
                guard isCurrent(generation) else { return }
                titled.formUnion(titles.keys)
                sliceTitles.merge(titles) { $1 }
                partial[folder.id] = update
                if progressive { showPartial(all) }
            }
        } catch {
            guard isCurrent(generation) else { return }
            failures[folder.id] = error.localizedDescription
        }
    }

    /// The titles in the slices' records, by the G-code's path, but for those in `known`. Like any
    /// record, one that is only in iCloud isn't downloaded for this.
    @concurrent private nonisolated static func sliceTitles(in library: ProjectGroup, at location: ProjectLocation,
                                                            except known: Set<String>) async -> [String: String] {
        struct Titled: Decodable { var title: String? }
        let files = library.allLooseFiles + library.allProjects.flatMap(\.files)
        return FolderAccess.withAccess(to: location) {
            var titles: [String: String] = [:]
            for file in files where SliceFileName.isSlice(file.url) {
                let path = LibraryFolder.path(of: file.url)
                let record = file.url.deletingLastPathComponent().appendingPathComponent(SliceRecord.fileName)
                guard !known.contains(path), let data = LibraryDetails.smallFile(record) else { continue }
                titles[path] = try? JSONDecoder().decode(Titled.self, from: data).title
            }
            return titles
        }
    }

    private func showPartial(_ folders: [LibraryFolder]) {
        let groups = folders.compactMap { partial[$0.id]?.library }
        guard !groups.isEmpty else { return }
        state = .loaded(Self.merge(groups))
        libraries = partial.mapValues(\.library)
        unreadFolders = folders.flatMap { partial[$0.id]?.unread ?? [] }
    }

    /// Settles the list and the note under it once every folder is read, failed, or timed out.
    private func finish(_ folders: [LibraryFolder], progressive: Bool) {
        let timeout = Self.readTimeout.formatted(.units(allowed: [.seconds], width: .wide))
        var notes: [String] = []
        var read: [LibraryFolder.ID: ProjectGroup] = [:]
        var incomplete: [String] = []
        var unread: [String] = []
        var silent: [String] = []
        for folder in folders {
            guard folder.isReachable else {
                notes.append(String(localized: "“\(folder.name)” can't be reached: it was moved or deleted, or Forge's access to it ended. Add it again, or remove it from the Library."))
                continue
            }
            if let failure = failures[folder.id] {
                notes.append(String(localized: "Couldn't read “\(folder.name)”: \(failure)"))
            } else if let update = partial[folder.id] {
                read[folder.id] = update.library
                incomplete += update.incomplete
                if !update.isComplete { unread += update.unread }
            } else {
                silent.append(folder.name)
            }
        }
        if read.isEmpty {
            if let failure = folders.lazy.compactMap({ self.failures[$0.id] }).first, folders.count == 1 {
                state = .failed(failure)
            } else if !silent.isEmpty && notes.isEmpty {
                state = .failed(String(localized: "iCloud didn't list \(silent.map { "“\($0)”" }.formatted(.list(type: .and))) within \(timeout). Check that you're online, open the folder once in the Files app, then choose Read Again."))
            } else {
                state = .failed(notes.joined(separator: "\n"))
            }
            return
        }
        let complete = unread.isEmpty && silent.isEmpty
        if complete || progressive {
            libraries = read
            state = .loaded(Self.merge(folders.compactMap { read[$0.id] }))
        }
        if !incomplete.isEmpty {
            notes.append(String(localized: "Some folders are nested too deeply to read in full: \(incomplete.formatted(.list(type: .and)))."))
        }
        if !unread.isEmpty || !silent.isEmpty {
            notes.append(String(localized: "Stopped after \(timeout): iCloud hasn't listed \((unread + silent).formatted(.list(type: .and))) yet. Open the folder in the Files app to fetch it, then choose Read Again."))
        }
        notice = notes.isEmpty ? nil : notes.joined(separator: "\n")
        let save = saveFolder
        if let update = partial[save.id], update.isComplete { SharedImports.publish(update.library, root: save.url) }
    }

    /// Keeps each added folder's name as Files shows it (`On My iPhone`, not `File Provider Storage`).
    private func updateNames(of folders: [LibraryFolder]) {
        guard !showsSamples else { return }
        let added = folders.filter { !$0.isAppFolder }
        guard !added.isEmpty else { return }
        let list = list
        Task {
            let names = await Task.detached { () -> [LibraryFolder.ID: String] in
                var names: [LibraryFolder.ID: String] = [:]
                for folder in added {
                    let name = FolderAccess.displayName(of: folder.location)
                    if name != folder.name {
                        list.rename(folder.id, to: name)
                        names[folder.id] = name
                    }
                }
                return names
            }.value
            guard !names.isEmpty else { return }
            self.folders = self.folders.map { $0.with(name: names[$0.id] ?? $0.name, isSaveLocation: $0.isSaveLocation) }
        }
    }

    /// One folder's group as it is; several folders' contents side by side under one root.
    static func merge(_ groups: [ProjectGroup]) -> ProjectGroup {
        guard groups.count != 1 else { return groups[0] }
        return ProjectGroup(url: groups.first?.url ?? URL.documentsDirectory, name: String(localized: "Library"),
                            groups: groups.flatMap(\.groups), projects: groups.flatMap(\.projects),
                            files: groups.flatMap(\.files))
    }

    // MARK: The first-save note

    /// A writer saved a new project into `root`.
    private func didSave(into root: URL?) {
        Task { await refresh(force: true) }
        guard !defaults.bool(forKey: Self.firstSaveNoteShownKey) else { return }
        let onThisDevice = root.map { folder(of: $0)?.isAppFolder ?? false } ?? false
        if onThisDevice && !showsSamples {
            firstSaveNoteDue = true
        } else {
            defaults.set(true, forKey: Self.firstSaveNoteShownKey)  // they already chose a folder
        }
    }

    /// The note was answered (either way); it never shows again.
    func dismissFirstSaveNote() {
        firstSaveNoteDue = false
        defaults.set(true, forKey: Self.firstSaveNoteShownKey)
    }

    /// The app's own *iCloud Drive › Thingforge* when the iCloud container is on (asked off the
    /// main thread: the first call can take a while); `nil` until then.
    func iCloudFolder() async -> URL? {
        await Task.detached {
            FileManager.default.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents", isDirectory: true)
        }.value
    }

    // MARK: Files

    /// The name a file has when it leaves the app: shared, saved, uploaded or printed.
    func leavingName(of file: URL) -> String {
        SliceFileName.leaving(file, title: sliceTitles[LibraryFolder.path(of: file)], project: project(containing: file)?.name)
    }

    private func project(containing file: URL) -> Project? {
        guard case .loaded(let root) = state else { return nil }
        let path = LibraryFolder.path(of: file)
        return root.allProjects.first { path.hasPrefix(LibraryFolder.path(of: $0.url) + "/") }
    }

    /// Whether a file is on this device (not just an iCloud placeholder), asked of the file
    /// system; `file.isInCloudOnly` is the same answer from when the folder was read.
    func isOnDevice(_ file: ProjectFile) -> Bool {
        FolderAccess.isOnDevice(file.url, in: location(of: file.url))
    }

    /// What the slicer wrote in a G-code file's header and footer; `nil` if unreadable, or if
    /// the file is only in iCloud and `download` is false (reading would fetch all of it).
    /// Cached for the session.
    func metadata(for file: ProjectFile, download: Bool = false) async -> GCodeDocument.Metadata? {
        guard file.kind == .gcode else { return nil }
        if let cached = metadataCache[file.url] { return cached }
        let location = location(of: file.url)
        if !download {
            guard !file.isInCloudOnly else { return nil }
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
        try await FolderAccess.read(file.url, in: location(of: file.url)) { url in
            try MeshImport.read(contentsOf: url)
        }
    }
}

extension LibraryFolderList {
    /// The app's list, in standard defaults, with the app's own folder in Documents.
    static var app: LibraryFolderList { LibraryFolderList(appFolderName: String(localized: "Thingforge")) }
}

@MainActor
extension LibraryFolder {
    /// Where the folder is, as Files names it: *On My iPhone*, *iCloud Drive*, or the folder it's in.
    var place: String {
        if isAppFolder { return Self.onThisDevice }
        let path = url.path
        if path.contains("/Mobile Documents/") { return String(localized: "iCloud Drive") }
        return url.deletingLastPathComponent().lastPathComponent
    }

    /// The place and name together, *On My iPhone › Thingforge*.
    var placeAndName: String { String(localized: "\(place) › \(name)") }

    static var onThisDevice: String {
        #if canImport(UIKit)
        UIDevice.current.userInterfaceIdiom == .pad ? String(localized: "On My iPad") : String(localized: "On My iPhone")
        #else
        String(localized: "On This Device")
        #endif
    }

    /// The path to compare folders by. String work only, never the file system: Library asks
    /// it for every card it draws. `/private/var/…` and `/var/…` are the same folder.
    nonisolated static func path(of url: URL) -> String {
        let path = url.standardizedFileURL.path
        return path.hasPrefix("/private/") ? String(path.dropFirst("/private".count)) : path
    }

    /// The same folder with another name or save-location mark.
    func with(name: String, isSaveLocation: Bool) -> LibraryFolder {
        LibraryFolder(id: id, url: url, name: name, isAppFolder: isAppFolder, isSaveLocation: isSaveLocation, isReachable: isReachable)
    }
}
