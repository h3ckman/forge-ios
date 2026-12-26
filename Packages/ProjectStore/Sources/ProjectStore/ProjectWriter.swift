// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// Writes what Forge creates, and nothing else (forge D-12): new project folders, their
/// `forge.json`, and Forge's own subfolders. Never renames, moves, or deletes the person's files.
public enum ProjectWriter {
    public enum WriteError: Error, Equatable {
        case noName
        /// The capture has changed in the project since it was read, perhaps on another device.
        case changedElsewhere
        /// The project, or the capture in it, isn't there any more.
        case projectMissing
    }

    /// Posted after a new project folder is written; `object` is the new folder's URL and
    /// `userInfo[locationKey]` the root it was written into. Lets the app notice every save
    /// (the first-save note, a fresh read of the Library) without each saver telling it.
    public static let didCreateProject = Notification.Name("ProjectWriter.didCreateProject")
    public static let locationKey = "location"
    /// Posted after a save into a project that was already there; `object` is its folder's URL.
    public static let didUpdateProject = Notification.Name("ProjectWriter.didUpdateProject")

    /// Copies `staged` (a folder laid out as a project: `forge.json`, `captures/…`) into a new
    /// project folder at the top of `location`, named `name` or `name 2`, `name 3`, … if taken.
    /// One coordinated write, so iCloud sees the folder arrive whole. Returns the new folder.
    public static func createProject(named name: String, from staged: URL, in location: ProjectLocation) async throws -> URL {
        guard !name.isEmpty else { throw WriteError.noName }
        let created = try await Task.detached(priority: .userInitiated) {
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
        NotificationCenter.default.post(name: didCreateProject, object: created, userInfo: [locationKey: location.url])
        return created
    }

    /// Saves `record` back into the capture it was continued from. The files `record` names that
    /// the capture's folder didn't have are copied from `staged` (laid out as the project), with
    /// `additions` (more files or folders there, such as `v2`), then `capture.json` is replaced.
    public static func updateProject(_ saved: SavedCapture, with record: CaptureRecord, from staged: URL, adding additions: [String] = []) async throws {
    }
}
