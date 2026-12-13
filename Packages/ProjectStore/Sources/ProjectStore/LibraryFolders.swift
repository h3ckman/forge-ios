// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// One folder the Library reads (forge D-12 rev 6): the app's own folder, always there, or a
/// folder the person added from the folder picker. Exactly one is where new projects save.
public struct LibraryFolder: Identifiable, Hashable, Sendable {
    public typealias ID = UUID

    public let id: ID
    public let url: URL
    /// The folder's name as Files shows it (for the app's own folder, the app's name).
    public let name: String
    /// The app's own folder, *On My iPhone › Thingforge*. Can't be removed.
    public let isAppFolder: Bool
    /// New projects save here.
    public let isSaveLocation: Bool
    /// The folder answered when it was last looked up. `false` when it was deleted, or its
    /// access was taken away (a bookmark that no longer resolves): the Library skips it and
    /// says so, and saving falls back to the app's own folder until it's back or removed.
    public let isReachable: Bool

    public init(id: ID, url: URL, name: String, isAppFolder: Bool, isSaveLocation: Bool, isReachable: Bool = true) {
        self.id = id
        self.url = url
        self.name = name
        self.isAppFolder = isAppFolder
        self.isSaveLocation = isSaveLocation
        self.isReachable = isReachable
    }

    /// How the folder is reached: an added folder needs its security scope opened.
    public var location: ProjectLocation {
        isAppFolder ? .onThisDevice(url) : .chosenFolder(url)
    }

    /// The app's own folder's identity, the same on every device and install.
    public static let appFolderID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
}

/// The list of added folders and which folder is the save location, kept across launches in
/// `UserDefaults` (bookmarks are small). Reads and writes it whole; the app's `ProjectsStore`
/// is the one place that changes it. An older single bookmark (`projects.folderBookmark`)
/// becomes an added folder that is the save location, once (D-12 rev 6's migration rule).
/// Sendable so its file system work can run off the main thread; its only reference is
/// `UserDefaults`, which Apple documents as thread-safe.
public struct LibraryFolderList: @unchecked Sendable {
    public static let foldersKey = "library.folders"
    public static let saveLocationKey = "library.saveLocation"
    public static let legacyBookmarkKey = "projects.folderBookmark"

    public enum ListError: Error, Equatable {
        case notAdded
        case appFolder
    }

    /// Making and resolving bookmarks, replaceable in tests.
    public struct Bookmarks: Sendable {
        public var make: @Sendable (URL) throws -> Data
        /// The folder for `data` and whether the bookmark is stale; throws when it no longer resolves.
        public var resolve: @Sendable (Data) throws -> (url: URL, isStale: Bool)

        public init(make: @escaping @Sendable (URL) throws -> Data,
                    resolve: @escaping @Sendable (Data) throws -> (url: URL, isStale: Bool)) {
            self.make = make
            self.resolve = resolve
        }

        public static let system = Bookmarks(
            make: { try $0.bookmarkData(options: ProjectLocationBookmark.creationOptions, includingResourceValuesForKeys: nil, relativeTo: nil) },
            resolve: { data in
                var stale = false
                let url = try URL(resolvingBookmarkData: data, options: ProjectLocationBookmark.resolutionOptions, relativeTo: nil, bookmarkDataIsStale: &stale)
                return (url, stale)
            }
        )
    }

    /// What's stored for one added folder: the bookmark, plus its last known path and name
    /// so a folder that can't be reached can still be named.
    struct Entry: Codable, Equatable {
        var id: UUID
        var bookmark: Data
        var path: String
        var name: String
    }

    public let defaults: UserDefaults
    public let appFolder: URL
    public let appFolderName: String
    public let bookmarks: Bookmarks

    public init(defaults: UserDefaults = .standard, appFolder: URL = URL.documentsDirectory,
                appFolderName: String = "Thingforge", bookmarks: Bookmarks = .system) {
        self.defaults = defaults
        self.appFolder = appFolder
        self.appFolderName = appFolderName
        self.bookmarks = bookmarks
    }

    /// The app's own folder first, then the added folders in the order they were added.
    /// Refreshes stale bookmarks; a folder that can't be reached stays listed as unreachable.
    /// Resolves every bookmark and checks each folder: file system work, so call it off the main thread.
    public func folders() -> [LibraryFolder] {
        migrate()
        let entries = load()
        var listed: [(entry: Entry, url: URL, reachable: Bool)] = []
        var refreshed = entries
        for (index, entry) in entries.enumerated() {
            guard let (url, stale) = try? bookmarks.resolve(entry.bookmark),
                  FolderAccess.withAccess(to: .chosenFolder(url), { Self.isFolder(url) }) else {
                listed.append((entry, URL(fileURLWithPath: entry.path, isDirectory: true), false))
                continue
            }
            if stale || url.path != entry.path {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let data = try? bookmarks.make(url) { refreshed[index].bookmark = data }
                refreshed[index].path = url.path
            }
            listed.append((entry, url, true))
        }
        if refreshed != entries { store(refreshed) }

        let saveID = effectiveSaveID(among: listed.map { ($0.entry.id, $0.reachable) })
        let app = LibraryFolder(id: LibraryFolder.appFolderID, url: appFolder, name: appFolderName,
                                isAppFolder: true, isSaveLocation: saveID == LibraryFolder.appFolderID)
        return [app] + listed.map {
            LibraryFolder(id: $0.entry.id, url: $0.url, name: $0.entry.name, isAppFolder: false,
                          isSaveLocation: $0.entry.id == saveID, isReachable: $0.reachable)
        }
    }

    /// Where new projects save: the chosen folder while it can be reached, else the app's own.
    public var saveLocation: ProjectLocation {
        folders().first(where: \.isSaveLocation)?.location ?? .onThisDevice(appFolder)
    }

    /// Adds `url` (from the folder picker; call while its security scope is open) and returns
    /// its id. A folder already in the list isn't added twice; the app's own folder is never
    /// added. `saveHere` also makes it the save location.
    @discardableResult
    public func add(_ url: URL, name: String? = nil, saveHere: Bool) throws -> LibraryFolder.ID {
        migrate()
        let standardized = Self.standardized(url)
        if standardized == Self.standardized(appFolder) {
            if saveHere { defaults.removeObject(forKey: Self.saveLocationKey) }
            return LibraryFolder.appFolderID
        }
        var entries = load()
        let id: UUID
        if let existing = entries.first(where: { Self.standardized(URL(fileURLWithPath: $0.path, isDirectory: true)) == standardized }) {
            id = existing.id
        } else {
            id = UUID()
            entries.append(Entry(id: id, bookmark: try bookmarks.make(url), path: url.path,
                                 name: name ?? url.lastPathComponent))
            store(entries)
        }
        if saveHere { defaults.set(id.uuidString, forKey: Self.saveLocationKey) }
        return id
    }

    /// Makes `id` the save location. Throws for a folder that isn't in the list.
    public func setSaveLocation(_ id: LibraryFolder.ID) throws {
        migrate()
        if id == LibraryFolder.appFolderID {
            defaults.removeObject(forKey: Self.saveLocationKey)
            return
        }
        guard load().contains(where: { $0.id == id }) else { throw ListError.notAdded }
        defaults.set(id.uuidString, forKey: Self.saveLocationKey)
    }

    /// Stops reading the folder (its files are untouched, D-12). If it was the save location,
    /// the app's own folder becomes it. The app's own folder can't be removed.
    public func remove(_ id: LibraryFolder.ID) throws {
        migrate()
        guard id != LibraryFolder.appFolderID else { throw ListError.appFolder }
        var entries = load()
        guard entries.contains(where: { $0.id == id }) else { throw ListError.notAdded }
        entries.removeAll { $0.id == id }
        store(entries)
        if storedSaveID == id { defaults.removeObject(forKey: Self.saveLocationKey) }
    }

    /// Keeps the name Files shows for an added folder, once it's been read.
    public func rename(_ id: LibraryFolder.ID, to name: String) {
        var entries = load()
        guard let index = entries.firstIndex(where: { $0.id == id }), entries[index].name != name else { return }
        entries[index].name = name
        store(entries)
    }

    // MARK: Storage

    /// The folder stored as the save location, reachable or not (`nil`: the app's own folder).
    public var storedSaveID: UUID? {
        defaults.string(forKey: Self.saveLocationKey).flatMap(UUID.init(uuidString:))
    }

    private func effectiveSaveID(among folders: [(id: UUID, reachable: Bool)]) -> UUID {
        guard let stored = storedSaveID, folders.contains(where: { $0.id == stored && $0.reachable }) else {
            return LibraryFolder.appFolderID
        }
        return stored
    }

    private func load() -> [Entry] {
        guard let data = defaults.data(forKey: Self.foldersKey) else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }

    private func store(_ entries: [Entry]) {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: Self.foldersKey) }
    }

    /// The single bookmark from before several folders becomes an added folder that is the
    /// save location. Runs once: the old key is removed after.
    private func migrate() {
        guard let data = defaults.data(forKey: Self.legacyBookmarkKey) else { return }
        defer { defaults.removeObject(forKey: Self.legacyBookmarkKey) }
        guard defaults.data(forKey: Self.foldersKey) == nil else { return }
        let path = (try? bookmarks.resolve(data))?.url.path ?? ""
        let name = path.isEmpty ? "" : URL(fileURLWithPath: path).lastPathComponent
        let id = UUID()
        store([Entry(id: id, bookmark: data, path: path, name: name)])
        defaults.set(id.uuidString, forKey: Self.saveLocationKey)
    }

    private static func isFolder(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    static func standardized(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}
