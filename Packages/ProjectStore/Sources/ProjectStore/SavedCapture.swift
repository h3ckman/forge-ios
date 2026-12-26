// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// A capture already saved in a project, as it was read to be continued: where it came from, its
/// record, and what its folder held then. `ProjectWriter.updateProject` saves it back.
public struct SavedCapture: Sendable {
    public let project: URL
    /// The Library folder the project is in, whose security scope reaches it.
    public let location: ProjectLocation
    /// The capture's folder, relative to the project: `captures/2026-12-10T1532`.
    public let folder: String
    public let record: CaptureRecord
    /// Every file and folder that was in the capture's folder, relative to it, whether or not
    /// `record` names it. New files take names that aren't here.
    public let paths: Set<String>
    /// `capture.json` as it was read, so a save can tell whether it has changed since.
    let contents: Data

    /// Why a saved capture can't be continued. Nothing was changed, and nothing was left behind.
    public enum ReadError: Error, Equatable {
        /// The project holds no capture, or is gone.
        case noCapture
        /// `capture.json` isn't a capture this version can make sense of.
        case unreadable
        /// `capture.json` holds more than this version reads, which a save would lose.
        case newerVersion
        /// Some of the capture is in iCloud and not on this device.
        case inCloudOnly
        /// A file the capture names isn't in the project.
        case missingFile(String)
    }

    /// Whether `project` holds a capture, readable or not. Call with the project's scope open.
    public static func exists(in project: URL) -> Bool {
        !captureFiles(in: project).isEmpty
    }

    /// Reads `project`'s newest capture and copies its files into `staging`, laid out as in the
    /// project. The project is only read. Throws rather than give part of a capture; `staging`,
    /// which must not exist yet, is gone again then.
    public static func newest(in project: URL, at location: ProjectLocation, copyingTo staging: URL) async throws -> SavedCapture {
        try await FolderAccess.read(project, in: location) { url in
            let newest = try newestCapture(in: url)
            let paths = paths(in: newest.folder)
            try requireFiles(of: newest.record, in: newest.folder, holding: paths)
            let folder = "\(ProjectLayout.capturesFolder)/\(newest.folder.lastPathComponent)"
            do {
                try copyFiles(of: newest.record, from: newest.folder, to: staging.appendingPathComponent(folder, isDirectory: true))
            } catch {
                try? FileManager.default.removeItem(at: staging)
                throw error
            }
            return SavedCapture(project: project, location: location, folder: folder, record: newest.record, paths: paths, contents: newest.contents)
        }
    }

    /// Whether `other` is the same capture with the same contents.
    public func isSame(as other: SavedCapture) -> Bool {
        project.standardizedFileURL == other.project.standardizedFileURL && folder == other.folder && contents == other.contents
    }

    /// Whether the project has something at `path` (relative to it) now, on this device or
    /// only in iCloud.
    public func projectHolds(_ path: String) -> Bool {
        FolderAccess.withAccess(to: location) { project.appendingPathComponent(path).isTaken }
    }

    // MARK: Which capture

    private struct Found {
        let folder: URL
        let record: CaptureRecord
        let contents: Data
    }

    /// Each capture's `capture.json`, on this device or not.
    private static func captureFiles(in project: URL) -> [URL] {
        let captures = project.appendingPathComponent(ProjectLayout.capturesFolder, isDirectory: true)
        let folders = (try? FileManager.default.contentsOfDirectory(at: captures, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return folders.map { $0.appendingPathComponent(CaptureRecord.fileName) }.filter(\.isTaken)
    }

    /// The newest capture. One that can't be read is dated by its folder's name, so an older one
    /// never stands in for it unnoticed.
    private static func newestCapture(in project: URL) throws -> Found {
        let captures = captureFiles(in: project).map { file in
            let folder = file.deletingLastPathComponent()
            let found = Result { try read(file) }
            let time = (try? found.get()).map { ProjectLayout.timestamp($0.record.created) } ?? folder.lastPathComponent
            return (time: time, folder: folder.lastPathComponent, found: found)
        }
        guard let newest = captures.max(by: { ($0.time, $0.folder) < ($1.time, $1.folder) }) else { throw ReadError.noCapture }
        return try newest.found.get()
    }

    private static func read(_ file: URL) throws -> Found {
        guard file.isOnDevice else { throw ReadError.inCloudOnly }
        let contents = try Data(contentsOf: file)
        let keepsAll: Bool
        do { keepsAll = try CaptureRecord.keepsAll(of: contents) } catch { throw ReadError.unreadable }
        guard keepsAll else { throw ReadError.newerVersion }
        guard let record = try? JSONDecoder.forge.decode(CaptureRecord.self, from: contents),
              (record.filePaths + record.folderPaths).allSatisfy(isInside) else { throw ReadError.unreadable }
        return Found(folder: file.deletingLastPathComponent(), record: record, contents: contents)
    }

    /// A path from a file is only followed inside the capture's folder.
    private static func isInside(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.split(separator: "/", omittingEmptySubsequences: false).contains { ["", ".", ".."].contains($0) }
    }

    // MARK: Its files

    /// Every path under `folder`, a placeholder under its file's name.
    private static func paths(in folder: URL) -> Set<String> {
        let found = (try? FileManager.default.subpathsOfDirectory(atPath: folder.path)) ?? []
        return Set(found.map { path in
            let parts = path.split(separator: "/").map(String.init)
            guard let name = parts.last, let real = ProjectScanner.fileName(ofPlaceholder: name) else { return path }
            return (parts.dropLast() + [real]).joined(separator: "/")
        })
    }

    /// Checks that all of `record`'s files are here before any is copied.
    private static func requireFiles(of record: CaptureRecord, in folder: URL, holding paths: Set<String>) throws {
        for file in record.filePaths where !paths.contains(file) { throw ReadError.missingFile(file) }
        var files = record.filePaths
        if let images = record.objectCaptureImages {
            guard paths.contains(where: { $0.hasPrefix(images + "/") }) else { throw ReadError.missingFile(images) }
        }
        for inside in record.folderPaths { files += paths.filter { $0.hasPrefix(inside + "/") } }
        for file in files where !folder.appendingPathComponent(file).isOnDevice { throw ReadError.inCloudOnly }
    }

    private static func copyFiles(of record: CaptureRecord, from folder: URL, to staged: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: staged, withIntermediateDirectories: true)
        for path in Set(record.filePaths + record.folderPaths) {
            let source = folder.appendingPathComponent(path)
            // A walk-around may have left no checkpoint.
            guard record.filePaths.contains(path) || path == record.objectCaptureImages || fm.fileExists(atPath: source.path) else { continue }
            let copy = staged.appendingPathComponent(path)
            try fm.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: copy)
        }
    }
}

extension CaptureRecord {
    /// The files the record names, relative to the capture's folder.
    var filePaths: [String] {
        photos.flatMap { [$0.file, $0.depth?.file, $0.depth?.intrinsics].compactMap(\.self) } + [model?.file].compactMap(\.self)
    }

    /// The folders it names, relative to the capture's folder: the walk-around's images and
    /// the checkpoint beside them, which is there only after some walk-arounds.
    var folderPaths: [String] {
        guard let objectCaptureImages else { return [] }
        return [objectCaptureImages, ProjectLayout.checkpointFolder(forImages: objectCaptureImages)].compactMap(\.self)
    }
}

extension URL {
    /// Something has this name: a file or folder, or the placeholder of one that's in iCloud.
    var isTaken: Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: path)
            || fm.fileExists(atPath: deletingLastPathComponent().appendingPathComponent(".\(lastPathComponent).icloud").path)
    }

    /// The file or folder is here to be read, not only listed from iCloud.
    var isOnDevice: Bool {
        guard FileManager.default.fileExists(atPath: path) else { return false }
        guard let values = try? resourceValues(forKeys: [.isDirectoryKey, .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]),
              values.isUbiquitousItem == true, values.isDirectory != true else { return true }
        return values.ubiquitousItemDownloadingStatus != .notDownloaded
    }
}
