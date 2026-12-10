// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// Reading the projects folder: security scope, file coordination (which also downloads a
/// file iCloud has evicted), and scanning off the main thread. Never writes (forge D-12).
public enum FolderAccess {
    /// Runs `body` with `location`'s security scope open (a no-op on this device's folder).
    public static func withAccess<T>(to location: ProjectLocation, _ body: () throws -> T) rethrows -> T {
        guard case .chosenFolder(let url) = location else { return try body() }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try body()
    }

    /// Scans the folder at `location` into groups, projects, and Unsorted, off the caller's actor.
    public static func scan(_ location: ProjectLocation) async throws -> ProjectGroup {
        try await Task.detached(priority: .userInitiated) {
            try withAccess(to: location) {
                if case .onThisDevice(let url) = location {
                    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                }
                return try ProjectScanner.scan(root: location.url)
            }
        }.value
    }

    /// The name Files shows for the folder (`On My iPhone`, not `File Provider Storage`).
    public static func displayName(of location: ProjectLocation) -> String {
        withAccess(to: location) {
            (try? location.url.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? location.url.lastPathComponent
        }
    }

    /// Whether `file` is on this device. `false` for an iCloud file that's only a placeholder
    /// (evicted, or never downloaded); reading it would download the whole file first.
    public static func isOnDevice(_ file: URL, in location: ProjectLocation) -> Bool {
        withAccess(to: location) {
            guard let values = try? file.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]),
                  values.isUbiquitousItem == true else { return true }  // not in iCloud: local
            return values.ubiquitousItemDownloadingStatus == .current
        }
    }

    /// Reads `file` through a coordinated read, so iCloud downloads it first if needed, and
    /// passes the readable URL to `body` (synchronous: the URL is only valid inside it).
    public static func read<T: Sendable>(
        _ file: URL,
        in location: ProjectLocation,
        _ body: @escaping @Sendable (URL) throws -> T
    ) async throws -> T {
        try await Task.detached(priority: .utility) {
            try withAccess(to: location) {
                var coordinationError: NSError?
                var result: Result<T, any Error>?
                NSFileCoordinator().coordinate(readingItemAt: file, options: [.withoutChanges], error: &coordinationError) { url in
                    result = Result { try body(url) }
                }
                if let coordinationError { throw coordinationError }
                guard let result else { throw CocoaError(.fileReadUnknown) }
                return try result.get()
            }
        }.value
    }
}
