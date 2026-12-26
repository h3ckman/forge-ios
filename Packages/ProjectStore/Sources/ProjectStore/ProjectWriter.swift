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
    /// names has been taken since; `projectMissing` when it's gone. Whatever fails, what this save
    /// added is removed again, and nothing else; `staged` is left alone.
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
                // One call for both: a writer of `capture.json` alone doesn't wait for the project's folder.
                NSFileCoordinator().coordinate(writingItemAt: saved.project, options: .forMerging,
                                               writingItemAt: captureFile, options: .forReplacing, error: &coordinationError) { project, captureFile in
                    do {
                        try update(project, captureFile, saved, contents: contents, adding: paths, from: staged, copy: copy)
                    } catch { writeError = error }
                }
                if let coordinationError { throw coordinationError }
                if let writeError { throw writeError }
            }
        }.value
        NotificationCenter.default.post(name: didUpdateProject, object: saved.project, userInfo: [locationKey: saved.location.url])
    }

    private static func update(_ project: URL, _ captureFile: URL, _ saved: SavedCapture, contents: Data, adding paths: [String], from staged: URL,
                               copy: @escaping (URL, URL) throws -> Void) throws {
        try requireUnchanged(captureFile, since: saved)
        guard !paths.contains(where: { project.appendingPathComponent($0).isTaken }) else { throw WriteError.changedElsewhere }
        var addition = Addition(copy: copy)
        do {
            for path in paths { try addition.add(staged.appendingPathComponent(path), at: project.appendingPathComponent(path)) }
            // Again, for a writer that doesn't coordinate.
            try requireUnchanged(captureFile, since: saved)
            try contents.write(to: captureFile, options: .atomic)
        } catch {
            addition.takeBack()
            throw error
        }
    }

    private static func requireUnchanged(_ captureFile: URL, since saved: SavedCapture) throws {
        guard captureFile.isTaken else { throw WriteError.projectMissing }
        guard try Data(contentsOf: captureFile) == saved.contents else { throw WriteError.changedElsewhere }
    }

    /// The files and folders one save has put in a project, to take out again if it fails.
    private struct Addition {
        let copy: (URL, URL) throws -> Void
        private var files: [URL] = []
        private var folders: [URL] = []

        init(copy: @escaping (URL, URL) throws -> Void) { self.copy = copy }

        /// Copies `item`, a folder file by file, so each is known to be this save's.
        mutating func add(_ item: URL, at destination: URL) throws {
            guard try item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
                try makeFolder(destination.deletingLastPathComponent())
                return try addFile(item, at: destination)
            }
            try makeFolder(destination)
            for name in try FileManager.default.contentsOfDirectory(atPath: item.path).sorted() {
                try add(item.appendingPathComponent(name), at: destination.appendingPathComponent(name))
            }
        }

        private mutating func addFile(_ file: URL, at destination: URL) throws {
            guard !destination.isTaken else { throw WriteError.changedElsewhere }
            do {
                try copy(file, destination)
                files.append(destination)
            } catch CocoaError.fileWriteFileExists {
                throw WriteError.changedElsewhere
            } catch {
                // The name was free, so half a copy there is this save's.
                files.append(destination)
                throw error
            }
        }

        /// Makes `folder` and the folders above it that aren't there.
        private mutating func makeFolder(_ folder: URL) throws {
            guard !FileManager.default.fileExists(atPath: folder.path) else { return }
            try makeFolder(folder.deletingLastPathComponent())
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            folders.append(folder)
        }

        /// Removes the files one by one, and each folder nothing else has been put in: `rmdir`
        /// takes only an empty one.
        func takeBack() {
            for file in files.reversed() { try? FileManager.default.removeItem(at: file) }
            for folder in folders.reversed() { rmdir(folder.path) }
        }
    }
}
