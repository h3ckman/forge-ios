// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// Writes what Forge creates, and nothing else (forge D-12): new project folders, their
/// `forge.json`, and Forge's own subfolders. Never renames, moves, or deletes the person's files.
public enum ProjectWriter {
    public enum WriteError: Error, Equatable {
        case noName
    }

    /// Copies `staged` (a folder laid out as a project: `forge.json`, `captures/…`) into a new
    /// project folder at the top of `location`, named `name` or `name 2`, `name 3`, … if taken.
    /// One coordinated write, so iCloud sees the folder arrive whole. Returns the new folder.
    public static func createProject(named name: String, from staged: URL, in location: ProjectLocation) async throws -> URL {
        guard !name.isEmpty else { throw WriteError.noName }
        return try await Task.detached(priority: .userInitiated) {
            try FolderAccess.withAccess(to: location) {
                let fm = FileManager.default
                let root = location.url
                try fm.createDirectory(at: root, withIntermediateDirectories: true)
                let unique = ProjectLayout.uniqueName(name) { fm.fileExists(atPath: root.appendingPathComponent($0).path) }
                let destination = root.appendingPathComponent(unique, isDirectory: true)

                var coordinationError: NSError?
                var copyError: (any Error)?
                NSFileCoordinator().coordinate(writingItemAt: destination, options: [], error: &coordinationError) { url in
                    do { try fm.copyItem(at: staged, to: url) } catch { copyError = error }
                }
                if let coordinationError { throw coordinationError }
                if let copyError { throw copyError }
                return destination
            }
        }.value
    }
}
