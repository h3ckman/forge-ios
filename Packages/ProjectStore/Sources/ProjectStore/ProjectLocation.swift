// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Where the projects folder is (forge D-12): a folder the person chose (kept as a
/// security-scoped bookmark), or the app's own folder on this device (*On My iPhone › Forge*).
/// The app's iCloud container comes later; it needs the iCloud capability.
public enum ProjectLocation: Hashable, Sendable {
    case chosenFolder(URL)
    case onThisDevice(URL)

    public var url: URL {
        switch self {
        case .chosenFolder(let url), .onThisDevice(let url): url
        }
    }

    /// The app's Documents folder, shown in Files as *On My iPhone › Forge*.
    public static var onThisDevice: ProjectLocation {
        .onThisDevice(URL.documentsDirectory)
    }
}

/// Remembers the chosen folder across launches.
public struct ProjectLocationBookmark {
    public let defaults: UserDefaults
    public let key: String

    public init(defaults: UserDefaults = .standard, key: String = "projects.folderBookmark") {
        self.defaults = defaults
        self.key = key
    }

    /// Saves `url`, which came from the folder picker. Call while its security scope is open.
    public func save(_ url: URL) throws {
        let data = try url.bookmarkData(options: Self.creationOptions, includingResourceValuesForKeys: nil, relativeTo: nil)
        defaults.set(data, forKey: key)
    }

    /// The saved folder, or `nil`. A stale bookmark is refreshed; one that no longer resolves
    /// (folder deleted, access revoked) is forgotten.
    public func resolve() -> URL? {
        guard let data = defaults.data(forKey: key) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: Self.resolutionOptions, relativeTo: nil, bookmarkDataIsStale: &stale) else {
            clear()
            return nil
        }
        if stale {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            try? save(url)
        }
        return url
    }

    public func clear() { defaults.removeObject(forKey: key) }

    /// Makes a bookmark for `url` without saving it: checks that bookmarks work here.
    public static func probe(_ url: URL) throws -> Data {
        try url.bookmarkData(options: creationOptions, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    #if os(macOS)
    static let creationOptions: URL.BookmarkCreationOptions = [.withSecurityScope]
    static let resolutionOptions: URL.BookmarkResolutionOptions = [.withSecurityScope]
    #else
    // iOS: a bookmark made while the picker's scope is open carries that scope.
    static let creationOptions: URL.BookmarkCreationOptions = []
    static let resolutionOptions: URL.BookmarkResolutionOptions = []
    #endif
}
