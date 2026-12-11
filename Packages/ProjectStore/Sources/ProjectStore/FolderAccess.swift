// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// Reading the projects folder: security scope, file coordination (which also downloads a
/// file iCloud has evicted), and scanning off the main thread. Never writes (forge D-12);
/// the only thing it creates is this device's own folder.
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
        var last: ScanUpdate?
        for try await update in updates(location) { last = update }
        guard let last else { throw CancellationError() }
        return last.library
    }

    /// What's been read so far.
    public struct ScanUpdate: Sendable {
        public let library: ProjectGroup
        /// Top-level folders not read yet, by name.
        public let unread: [String]
        /// Top-level folders only partly read (too deep), by name.
        public let incomplete: [String]
        public var isComplete: Bool { unread.isEmpty }
    }

    /// Reads the folder at `location` and yields the library as it grows: first the root's own
    /// files (one listing), then again as each top-level folder is read. Only listings and
    /// attributes are read, never file contents, so nothing in iCloud is downloaded. Folders
    /// are read `parallel` at a time on their own threads (an iCloud listing can wait on the
    /// network); stopping the iteration stops the reading. Throws only if the root can't be listed.
    public static func updates(_ location: ProjectLocation, parallel: Int = 4,
                               limits: ProjectScanner.Limits = .standard) -> AsyncThrowingStream<ScanUpdate, any Error> {
        AsyncThrowingStream { continuation in
            let run = ScanRun()
            continuation.onTermination = { _ in run.stop() }
            let queue = OperationQueue()
            queue.name = "Forge projects folder"
            queue.qualityOfService = .userInitiated
            queue.maxConcurrentOperationCount = max(1, parallel)
            queue.addOperation {
                let scoped = location.startAccess()
                let top: ProjectScanner.TopLevel
                do {
                    if case .onThisDevice(let url) = location {
                        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    }
                    top = try ProjectScanner.TopLevel(root: location.url)
                } catch {
                    if scoped { location.stopAccess() }
                    continuation.finish(throwing: error)
                    return
                }
                run.begin(top)
                continuation.yield(run.update())
                let done = BlockOperation {
                    withExtendedLifetime(queue) {}
                    if scoped { location.stopAccess() }
                    continuation.finish()
                }
                for folder in top.folders {
                    let read = BlockOperation {
                        guard !run.isStopped else { return }
                        let result = ProjectScanner.read(folder: folder, limits: limits) { run.isStopped }
                        guard !run.isStopped else { return }
                        continuation.yield(run.add(result))
                    }
                    done.addDependency(read)
                    queue.addOperation(read)
                }
                queue.addOperation(done)
            }
        }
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
            return values.ubiquitousItemDownloadingStatus != .notDownloaded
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

extension ProjectLocation {
    /// Opens the security scope of a chosen folder; `true` if it has to be closed again.
    func startAccess() -> Bool {
        guard case .chosenFolder(let url) = self else { return false }
        return url.startAccessingSecurityScopedResource()
    }

    func stopAccess() {
        if case .chosenFolder(let url) = self { url.stopAccessingSecurityScopedResource() }
    }
}

/// The state of one `FolderAccess.updates` run, shared by its reading threads.
private final class ScanRun: @unchecked Sendable {
    private let lock = NSLock()
    private var stopped = false
    private var top: ProjectScanner.TopLevel?
    private var results: [ProjectScanner.FolderResult] = []

    var isStopped: Bool { lock.withLock { stopped } }
    func stop() { lock.withLock { stopped = true } }
    func begin(_ top: ProjectScanner.TopLevel) { lock.withLock { self.top = top } }

    func add(_ result: ProjectScanner.FolderResult) -> FolderAccess.ScanUpdate {
        lock.withLock { results.append(result) }
        return update()
    }

    func update() -> FolderAccess.ScanUpdate {
        lock.withLock {
            guard let top else { preconditionFailure("update before the top level was read") }
            let read = Set(results.map(\.url))
            return FolderAccess.ScanUpdate(
                library: top.library(with: results),
                unread: top.folders.filter { !read.contains($0) }.map(\.lastPathComponent),
                incomplete: results.filter { !$0.isComplete }.map(\.url.lastPathComponent).sorted()
            )
        }
    }
}
