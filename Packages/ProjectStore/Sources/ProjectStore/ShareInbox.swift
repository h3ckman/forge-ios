// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// What the share extension hands to the app. The extension can't reach the projects folder
/// (its bookmark belongs to the app), so it copies what was shared into the app group's
/// inbox with a `request.json`, and the app files it into a project the next time it's active.
/// The shared originals are only read, never moved (D-12).
public struct ShareRequest: Codable, Sendable, Hashable {
    public enum Target: Codable, Sendable, Hashable {
        /// A new project with this name (made unique if taken).
        case newProject(name: String)
        /// An existing project, by its path under the projects folder; a new project with
        /// `name` if it's gone by the time the app looks.
        case existing(relativePath: String, name: String)
    }

    public struct SharedFile: Codable, Sendable, Hashable {
        /// The file's name in the request's `files/` folder.
        public var name: String
        /// The link it was downloaded from, if it came as a link.
        public var url: URL?

        public init(name: String, url: URL? = nil) {
            self.name = name
            self.url = url
        }
    }

    public var id: UUID
    public var created: Date
    public var files: [SharedFile]
    /// The page that was shared (Printables, MakerWorld, …) when it wasn't a file.
    public var pageURL: URL?
    /// The shared item's title, as the sharing app gave it.
    public var title: String?
    /// Who made it and under what licence, when the source says (a catalogue item, D-33).
    public var author: String?
    public var license: String?
    public var target: Target

    public init(id: UUID = UUID(), created: Date = .now, files: [SharedFile], pageURL: URL? = nil, title: String? = nil,
                author: String? = nil, license: String? = nil, target: Target) {
        self.id = id
        self.created = created
        self.files = files
        self.pageURL = pageURL
        self.title = title
        self.author = author
        self.license = license
        self.target = target
    }
}

/// A project the share extension offers as a destination: the app writes the list whenever
/// it scans the projects folder.
public struct ProjectChoice: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    /// Path under the projects folder.
    public var relativePath: String
    public var id: String { relativePath }

    public init(name: String, relativePath: String) {
        self.name = name
        self.relativePath = relativePath
    }
}

/// What filing a request did.
public struct ShareImportResult: Sendable, Hashable {
    public var project: URL
    public var projectName: String
    public var files: [String]
    public var createdProject: Bool
}

public struct ShareInbox: Sendable {
    public static let requestFileName = "request.json"
    public static let filesFolder = "files"
    static let directoryFileName = "projects.json"

    /// `<app group>/Inbox`; also holds the project list for the extension.
    public let root: URL

    public init(root: URL) {
        self.root = root
    }

    /// The inbox in the app group named by the bundle's `ForgeAppGroup` Info.plist key, or
    /// `nil` when the group isn't available (an unsigned build).
    public init?(bundle: Bundle = .main) {
        guard let group = bundle.object(forInfoDictionaryKey: "ForgeAppGroup") as? String, !group.isEmpty,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { return nil }
        self.init(root: container.appendingPathComponent("Inbox", isDirectory: true))
    }

    // MARK: Extension side

    /// A fresh folder for one request; put the shared files in its `files/` folder, then `submit`.
    public func newRequestFolder() throws -> URL {
        let folder = root.appendingPathComponent("pending-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent(Self.filesFolder), withIntermediateDirectories: true)
        return folder
    }

    /// Writes `request.json` last, so the app never sees a half-copied request.
    public func submit(_ request: ShareRequest, in folder: URL) throws {
        try JSONEncoder.forge.encode(request).write(to: folder.appendingPathComponent(Self.requestFileName), options: .atomic)
    }

    /// Removes a request folder (a cancelled share, or one the app has filed).
    public func discard(_ folder: URL) {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The projects the app last saw, for the extension's picker.
    public func projectChoices() -> [ProjectChoice] {
        guard let data = try? Data(contentsOf: root.appendingPathComponent(Self.directoryFileName)) else { return [] }
        return (try? JSONDecoder.forge.decode([ProjectChoice].self, from: data)) ?? []
    }

    // MARK: App side

    public func writeProjectChoices(_ choices: [ProjectChoice]) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder.forge.encode(choices).write(to: root.appendingPathComponent(Self.directoryFileName), options: .atomic)
    }

    /// Submitted requests, oldest first. Folders without a readable `request.json` are skipped
    /// (still being written, or not a request).
    public func pending() -> [(folder: URL, request: ShareRequest)] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders.compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent(Self.requestFileName)),
                  let request = try? JSONDecoder.forge.decode(ShareRequest.self, from: data) else { return nil }
            return (folder, request)
        }
        .sorted { $0.request.created < $1.request.created }
    }

    /// Files one request into `location` and removes it from the inbox.
    public func file(_ request: ShareRequest, from folder: URL, into location: ProjectLocation) async throws -> ShareImportResult {
        let result = try await ShareFiling.file(request, files: folder.appendingPathComponent(Self.filesFolder), into: location)
        discard(folder)
        return result
    }
}

/// Puts shared files into projects. Only ever adds: new files get free names, `forge.json`
/// gains `sources`, nothing is renamed, replaced or removed (D-12).
enum ShareFiling {
    static func file(_ request: ShareRequest, files: URL, into location: ProjectLocation) async throws -> ShareImportResult {
        switch request.target {
        case .newProject(let name):
            return try await newProject(name, request, files: files, in: location)
        case .existing(let relativePath, let name):
            let project = location.url.appendingPathComponent(relativePath, isDirectory: true)
            let exists = FolderAccess.withAccess(to: location) {
                var isFolder: ObjCBool = false
                return FileManager.default.fileExists(atPath: project.path, isDirectory: &isFolder) && isFolder.boolValue
            }
            guard exists, !relativePath.isEmpty, !relativePath.split(separator: "/").contains("..") else {
                return try await newProject(name, request, files: files, in: location)
            }
            return try await Task.detached(priority: .userInitiated) {
                try FolderAccess.withAccess(to: location) { try addFiles(request, from: files, to: project) }
            }.value
        }
    }

    private static func newProject(_ name: String, _ request: ShareRequest, files: URL, in location: ProjectLocation) async throws -> ShareImportResult {
        let fm = FileManager.default
        let staged = fm.temporaryDirectory.appendingPathComponent("share-\(request.id.uuidString)", isDirectory: true)
        try? fm.removeItem(at: staged)
        try fm.createDirectory(at: staged, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staged) }
        var names: [String] = []
        for file in request.files {
            let name = freeName(file.name, in: staged)
            try fm.copyItem(at: files.appendingPathComponent(file.name), to: staged.appendingPathComponent(name))
            names.append(name)
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let projectName = !trimmed.isEmpty ? trimmed
            : request.title ?? request.files.first.map { ($0.name as NSString).deletingPathExtension } ?? request.id.uuidString
        let forgeFile = ForgeProjectFile(name: projectName, sources: sources(request, names: names))
        try JSONEncoder.forge.encode(forgeFile).write(to: staged.appendingPathComponent(ProjectLayout.forgeFileName))
        let project = try await ProjectWriter.createProject(named: ProjectLayout.projectFolderName(from: projectName, maxLength: 60) ?? request.id.uuidString, from: staged, in: location)
        return ShareImportResult(project: project, projectName: project.lastPathComponent, files: names, createdProject: true)
    }

    private static func addFiles(_ request: ShareRequest, from files: URL, to project: URL) throws -> ShareImportResult {
        let fm = FileManager.default
        var names: [String] = []
        for file in request.files {
            let name = freeName(file.name, in: project)
            let destination = project.appendingPathComponent(name)
            try coordinatedWrite(destination) { url in
                try fm.copyItem(at: files.appendingPathComponent(file.name), to: url)
            }
            names.append(name)
        }
        let forgeURL = project.appendingPathComponent(ProjectLayout.forgeFileName)
        try coordinatedWrite(forgeURL, options: .forMerging) { url in
            var forgeFile: ForgeProjectFile
            if let data = try? Data(contentsOf: url) {
                // A forge.json Forge can't read is left exactly as it is.
                guard let existing = try? JSONDecoder.forge.decode(ForgeProjectFile.self, from: data) else { return }
                forgeFile = existing
            } else {
                forgeFile = ForgeProjectFile(name: project.lastPathComponent)
            }
            forgeFile.sources = (forgeFile.sources ?? []) + sources(request, names: names)
            try JSONEncoder.forge.encode(forgeFile).write(to: url, options: .atomic)
        }
        return ShareImportResult(project: project, projectName: project.lastPathComponent, files: names, createdProject: false)
    }

    static func sources(_ request: ShareRequest, names: [String]) -> [ImportedSource] {
        if names.isEmpty {
            return [ImportedSource(file: nil, url: request.pageURL, title: request.title, author: request.author, license: request.license, imported: request.created)]
        }
        return zip(request.files, names).map { file, name in
            ImportedSource(file: name, url: file.url ?? request.pageURL, title: request.title, author: request.author, license: request.license, imported: request.created)
        }
    }

    /// `name`, or `name 2.ext`, `name 3.ext`, … whichever is free in `folder`.
    static func freeName(_ name: String, in folder: URL) -> String {
        let fm = FileManager.default
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        let free = ProjectLayout.uniqueName(base) { candidate in
            fm.fileExists(atPath: folder.appendingPathComponent(ext.isEmpty ? candidate : "\(candidate).\(ext)").path)
        }
        return ext.isEmpty ? free : "\(free).\(ext)"
    }

    private static func coordinatedWrite(_ url: URL, options: NSFileCoordinator.WritingOptions = [], _ body: (URL) throws -> Void) throws {
        var coordinationError: NSError?
        var bodyError: (any Error)?
        NSFileCoordinator().coordinate(writingItemAt: url, options: options, error: &coordinationError) { url in
            do { try body(url) } catch { bodyError = error }
        }
        if let coordinationError { throw coordinationError }
        if let bodyError { throw bodyError }
    }
}
