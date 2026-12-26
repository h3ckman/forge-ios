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
    /// the capture didn't have are copied from `staged` (laid out as the project), with
    /// `additions` (more files or folders there, such as `v2`), then `capture.json` is replaced
    /// in one step. Nothing else in the project is touched, its `forge.json` included.
    ///
    /// Throws `changedElsewhere` when `capture.json` isn't as it was read, or one of the new
    /// names has been taken since. Whatever fails, what this save added is removed again and
    /// the project is as it was; `staged` is left alone.
    public static func updateProject(_ saved: SavedCapture, with record: CaptureRecord, from staged: URL, adding additions: [String] = []) async throws {
        try await updateProject(saved, with: record, from: staged, adding: additions) { try FileManager.default.copyItem(at: $0, to: $1) }
    }

    /// `updateProject(_:with:from:adding:)`, copying with `copy`, where a test steps in.
    static func updateProject(_ saved: SavedCapture, with record: CaptureRecord, from staged: URL, adding additions: [String] = [],
                              copy: @escaping @Sendable (URL, URL) throws -> Void) async throws {
        let contents = try JSONEncoder.forge.encode(record)
        let before = Set(saved.record.filePaths + saved.record.folderPaths)
        let new = Set(record.filePaths + record.folderPaths).subtracting(before)
            // A walk-around may have left no checkpoint.
            .filter { !record.folderPaths.contains($0) || $0 == record.objectCaptureImages || staged.appendingPathComponent("\(saved.folder)/\($0)").isTaken }
        let paths = new.sorted().map { "\(saved.folder)/\($0)" } + additions
        try await Task.detached(priority: .userInitiated) {
            try FolderAccess.withAccess(to: saved.location) {
                var coordinationError: NSError?
                var writeError: (any Error)?
                // Reading `capture.json` first downloads it when iCloud has evicted it since.
                let captureFile = saved.project.appendingPathComponent(saved.folder, isDirectory: true).appendingPathComponent(CaptureRecord.fileName)
                NSFileCoordinator().coordinate(readingItemAt: captureFile, options: [], error: &coordinationError) { _ in }
                if let coordinationError { throw coordinationError }
                NSFileCoordinator().coordinate(writingItemAt: saved.project, options: .forMerging, error: &coordinationError) { project in
                    do { try update(project, saved, contents: contents, adding: paths, from: staged, copy: copy) } catch { writeError = error }
                }
                if let coordinationError { throw coordinationError }
                if let writeError { throw writeError }
            }
        }.value
        NotificationCenter.default.post(name: didUpdateProject, object: saved.project, userInfo: [locationKey: saved.location.url])
    }

    private static func update(_ project: URL, _ saved: SavedCapture, contents: Data, adding paths: [String], from staged: URL,
                               copy: (URL, URL) throws -> Void) throws {
        let fm = FileManager.default
        let captureFile = project.appendingPathComponent(saved.folder, isDirectory: true).appendingPathComponent(CaptureRecord.fileName)
        guard captureFile.isTaken else { throw WriteError.projectMissing }
        guard try Data(contentsOf: captureFile) == saved.contents else { throw WriteError.changedElsewhere }
        guard !paths.contains(where: { project.appendingPathComponent($0).isTaken }) else { throw WriteError.changedElsewhere }

        var added: [URL] = []
        var addedFolders: [URL] = []
        do {
            for path in paths {
                let destination = project.appendingPathComponent(path)
                try addFolder(destination.deletingLastPathComponent(), noting: &addedFolders)
                do {
                    try copy(staged.appendingPathComponent(path), destination)
                    added.append(destination)
                } catch {
                    // Half a copy is this save's to remove; a file already there never is.
                    if (error as? CocoaError)?.code != .fileWriteFileExists { added.append(destination) }
                    throw error
                }
            }
            try contents.write(to: captureFile, options: .atomic)
        } catch {
            for item in added.reversed() { try? fm.removeItem(at: item) }
            // `rmdir` removes only a folder nothing else has been put in.
            for folder in addedFolders.reversed() { rmdir(folder.path) }
            throw error
        }
    }

    /// Makes `folder` and the folders above it that aren't there, noting each one made.
    private static func addFolder(_ folder: URL, noting made: inout [URL]) throws {
        guard !FileManager.default.fileExists(atPath: folder.path) else { return }
        try addFolder(folder.deletingLastPathComponent(), noting: &made)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        made.append(folder)
    }
}
