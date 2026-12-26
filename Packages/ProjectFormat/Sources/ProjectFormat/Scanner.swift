// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Reads a projects folder as groups, projects, and loose files, without changing it
/// (forge D-12: nothing moves, nothing is renamed, nothing is written).
///
/// How a folder is read:
/// - **Part of a project:** subfolders named like a project's own parts (`v1`, `v003 taller`,
///   `stl`, `files`, `source`, `images`, `slices`, …), and, in a folder that has models,
///   subfolders holding only G-code (slice folders such as `fitkit2_0.4nozzle_PLAplus`).
/// - **Project:** a folder with a `forge.json`, or one with models or G-code (directly or in
///   its parts) and no other subfolders that hold any.
/// - **Group:** a folder whose other subfolders hold projects. Its own models and G-code, if
///   any, show as the group's loose files.
/// - **Hidden:** folders with neither, and code checkouts (a `.git` folder, `platformio.ini`, …).
///   The root's own files are "Unsorted".
public enum ProjectScanner {
    /// The file an iCloud placeholder's name stands for, `report.stl` for `.report.stl.icloud`;
    /// `nil` for any other name.
    public static func fileName(ofPlaceholder name: String) -> String? { Node.placeholderName(name) }

    /// How far the scanner goes. Folders deeper than `maxDepth` below the root are not read
    /// (projects sit a few levels down; anything deeper is usually an archive or a checkout).
    public struct Limits: Sendable {
        public var maxDepth: Int
        public init(maxDepth: Int = 10) { self.maxDepth = maxDepth }
        public static let standard = Limits()
    }

    /// Scans `root` and everything under it. Hidden files, `__MACOSX`, and symbolic links
    /// are skipped. Throws only if `root` itself can't be read.
    public static func scan(root: URL, limits: Limits = .standard) throws -> ProjectGroup {
        let top = try TopLevel(root: root)
        return top.library(with: top.folders.map { read(folder: $0, limits: limits) })
    }

    /// The root's own listing: its loose files and the folders to read next. Reading the root
    /// this way first lets a caller show the loose files at once and read each top-level
    /// folder on its own (in parallel, and stopping when it has waited long enough).
    public struct TopLevel: Sendable {
        public let root: URL
        /// The folders in the root, by name. Each one is read with `ProjectScanner.read(folder:)`.
        public let folders: [URL]
        let node: Node

        /// Lists `root` (one directory listing, no file contents). Throws if it can't be read.
        public init(root: URL) throws {
            self.root = root
            let entries = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: Node.keys, options: [])
            node = Node.make(root, entries: entries) { _ in nil }
            folders = node.subfolderURLs.sorted { a, b in
                a.lastPathComponent.compare(b.lastPathComponent, options: [.caseInsensitive, .numeric]) == .orderedAscending
            }
        }

        /// The library from the root's files and the folders read so far.
        public func library(with results: [FolderResult]) -> ProjectGroup {
            let children = results.compactMap(\.classified)
            return ProjectGroup(
                url: root,
                name: root.lastPathComponent,
                groups: children.compactMap(\.group).sorted(by: nameOrder),
                projects: children.compactMap(\.project).sorted(by: nameOrder),
                files: files(of: node, relativeTo: node).sorted(by: fileOrder)
            )
        }
    }

    /// One top-level folder, read and classified.
    public struct FolderResult: Sendable {
        public let url: URL
        let classified: Classified?
        /// `false` if part of it wasn't read: `shouldStop` said so, or it was deeper than the limits.
        public let isComplete: Bool
    }

    /// Reads `folder` and everything under it (listings and file attributes, never contents)
    /// and classifies it. `shouldStop` is checked before every listing.
    public static func read(folder: URL, limits: Limits = .standard, shouldStop: () -> Bool = { false }) -> FolderResult {
        var complete = true
        let node = Node.read(folder, depth: 1, limits: limits, shouldStop: shouldStop, complete: &complete)
        return FolderResult(url: folder, classified: node.flatMap(classify), isComplete: complete)
    }

    /// Names that mark a subfolder as part of the project around it (case-insensitive).
    public static let partFolderNames: Set<String> = [
        "stl", "stls", "3mf", "obj", "step", "files", "file", "parts", "models", "model",
        "source", "sources", "src", "cad", "scad", "profiles", "fonts", "docs", "license", "licenses",
        "images", "image", "img", "imgs", "photos", "pictures", "pics", "renders", "previews",
        "gcode", "gcodes", "sliced", "slices", "prints", "print files", "captures",
    ]

    /// `v1`, `v2_740mm`, `v003 taller arches`, `V10-final`, `v3a_facedown`: iteration folders
    /// (a `v`, a number, at most one letter, then nothing or a non-letter).
    static func isIterationName(_ name: String) -> Bool {
        let lower = name.lowercased()
        guard lower.first == "v" else { return false }
        let rest = lower.dropFirst()
        guard let first = rest.first, first.isNumber else { return false }
        var tail = rest.drop { $0.isNumber }
        if let letter = tail.first, letter.isLetter { tail = tail.dropFirst() }
        return tail.first.map { !$0.isLetter } ?? true
    }

    static func isPartName(_ name: String) -> Bool {
        partFolderNames.contains(name.lowercased()) || isIterationName(name) || hasFormatWord(name)
    }

    /// `MRIFLE_MECH_PARTS_STL`, `Reload STL v4`, `dock-3mf`: a word naming a model format.
    static func hasFormatWord(_ name: String) -> Bool {
        let words = name.lowercased().split { !$0.isLetter && !$0.isNumber }
        return words.contains { ["stl", "stls", "3mf"].contains($0) }
    }

    /// Files that mark a folder as a code checkout (firmware, tools): skipped with
    /// everything inside, so their sample files don't show up as projects.
    public static let codeCheckoutMarkers = [".git", "platformio.ini", "package.json", "Package.swift"]

    // MARK: - Classification

    enum Classified: Sendable {
        case project(Project)
        case group(ProjectGroup)
        var project: Project? { if case .project(let p) = self { p } else { nil } }
        var group: ProjectGroup? { if case .group(let g) = self { g } else { nil } }
    }

    static func classify(_ node: Node) -> Classified? {
        if node.hasForgeFile {
            return .project(project(node, parts: node.subfolders))
        }
        var parts = node.subfolders.filter { isPartName($0.name) }
        var others = node.subfolders.filter { !isPartName($0.name) }
        let hasModels = node.files.contains { $0.kind == .model } || parts.contains { $0.containsModels }
        if hasModels {
            // Slice folders: G-code only, inside a folder that has the models.
            let sliceFolders = others.filter { $0.containsPrintables && !$0.containsModels }
            parts += sliceFolders
            others.removeAll { o in sliceFolders.contains { $0.url == o.url } }
        }
        let ownContent = !node.files.isEmpty || parts.contains { $0.containsPrintables }
        let children = others.compactMap { classify($0) }
        if children.isEmpty {
            return ownContent ? .project(project(node, parts: parts)) : nil
        }
        // A group: its projects and groups, plus its own files (and those in its parts) loose.
        let loose = files(of: node, relativeTo: node) + parts.flatMap { files(of: $0, relativeTo: node) }
        return .group(ProjectGroup(
            url: node.url,
            name: node.name,
            groups: children.compactMap(\.group).sorted(by: nameOrder),
            projects: children.compactMap(\.project).sorted(by: nameOrder),
            files: loose.sorted(by: fileOrder)
        ))
    }

    private static func project(_ node: Node, parts: [Node]) -> Project {
        let all = files(of: node, relativeTo: node) + parts.flatMap { files(of: $0, relativeTo: node) }
        return Project(url: node.url, name: node.name, files: all.sorted(by: fileOrder), isForgeProject: node.hasForgeFile)
    }

    /// The node's own files plus, recursively, those of every subfolder.
    static func files(of node: Node, relativeTo base: Node) -> [ProjectFile] {
        let folder = relativePath(of: node.url, in: base.url)
        let own = node.files.map {
            ProjectFile(url: $0.url, kind: $0.kind, folder: folder, size: $0.size, modified: $0.modified, isInCloudOnly: $0.isInCloudOnly)
        }
        if node.url == base.url { return own }  // the base's subfolders are handled by the caller
        return own + node.subfolders.flatMap { files(of: $0, relativeTo: base) }
    }

    private static func relativePath(of url: URL, in base: URL) -> String {
        let path = url.standardizedFileURL.path
        let basePath = base.standardizedFileURL.path
        guard path.hasPrefix(basePath) else { return url.lastPathComponent }
        return String(path.dropFirst(basePath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    static func nameOrder<T: Identifiable>(_ a: T, _ b: T) -> Bool where T.ID == URL {
        a.id.lastPathComponent.compare(b.id.lastPathComponent, options: [.caseInsensitive, .numeric]) == .orderedAscending
    }

    static func fileOrder(_ a: ProjectFile, _ b: ProjectFile) -> Bool {
        if a.folder != b.folder {
            return a.folder.compare(b.folder, options: [.caseInsensitive, .numeric]) == .orderedAscending
        }
        return a.name.compare(b.name, options: [.caseInsensitive, .numeric]) == .orderedAscending
    }
}

// MARK: - The folder tree, read once

/// One folder as read from disk: its printable files and its subfolders.
struct Node: Sendable {
    struct File: Sendable { let url: URL; let kind: ProjectFile.Kind; let size: Int64?; let modified: Date?; let isInCloudOnly: Bool }

    let url: URL
    let files: [File]
    let subfolders: [Node]
    /// Subfolders found in the listing (read or not).
    let subfolderURLs: [URL]
    let hasForgeFile: Bool
    /// Models anywhere in this folder or below.
    let containsModels: Bool
    /// Models or G-code anywhere in this folder or below.
    let containsPrintables: Bool

    var name: String { url.lastPathComponent }

    #if canImport(Darwin)
    static let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey,
                                         .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]
    #else
    static let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
    #endif

    /// Reads `url` and its subfolders, depth first. `nil` for a code checkout. Unreadable
    /// subfolders count as empty.
    static func read(_ url: URL, depth: Int, limits: ProjectScanner.Limits, shouldStop: () -> Bool, complete: inout Bool) -> Node? {
        guard depth <= limits.maxDepth, !shouldStop() else {
            complete = false
            return Node(url: url, files: [], subfolders: [], subfolderURLs: [], hasForgeFile: false, containsModels: false, containsPrintables: false)
        }
        let entries = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: [])) ?? []
        if isCheckout(entries) { return nil }
        var childComplete = complete
        let node = make(url, entries: entries) { child in
            read(child, depth: depth + 1, limits: limits, shouldStop: shouldStop, complete: &childComplete)
        }
        complete = childComplete
        return node
    }

    /// A folder with a marker file (`.git`, `platformio.ini`, …): skipped with everything inside.
    static func isCheckout(_ entries: [URL]) -> Bool {
        entries.contains { ProjectScanner.codeCheckoutMarkers.contains($0.lastPathComponent) }
    }

    /// Builds a node from a listing; `readSubfolder` reads (or skips) each subfolder.
    static func make(_ url: URL, entries: [URL], readSubfolder: (URL) -> Node?) -> Node {
        var files: [File] = []
        var subfolderURLs: [URL] = []
        var hasForgeFile = false
        for entry in entries {
            let name = entry.lastPathComponent
            if name.hasPrefix(".") {
                // An iCloud placeholder (`.name.stl.icloud`) stands for a file not on this device.
                if let placeholder = placeholderName(name), let kind = ProjectFile.kind(forName: placeholder) {
                    files.append(File(url: url.appendingPathComponent(placeholder), kind: kind, size: nil, modified: nil, isInCloudOnly: true))
                }
                continue
            }
            if name == "__MACOSX" { continue }
            let values = try? entry.resourceValues(forKeys: Set(keys))
            if values?.isSymbolicLink == true { continue }  // no cycles, no surprises
            if values?.isDirectory == true {
                subfolderURLs.append(entry)
            } else if name == "forge.json" {
                hasForgeFile = true
            } else if let kind = ProjectFile.kind(forName: name) {
                files.append(File(url: entry, kind: kind, size: values?.fileSize.map(Int64.init),
                                  modified: values?.contentModificationDate, isInCloudOnly: values.map(isInCloudOnly) ?? false))
            }
        }
        let subfolders = subfolderURLs.compactMap(readSubfolder)
        let containsModels = files.contains { $0.kind == .model } || subfolders.contains(where: \.containsModels)
        let containsPrintables = !files.isEmpty || subfolders.contains(where: \.containsPrintables)
        return Node(url: url, files: files, subfolders: subfolders, subfolderURLs: subfolderURLs, hasForgeFile: hasForgeFile,
                    containsModels: containsModels, containsPrintables: containsPrintables)
    }

    /// `report.stl` for `.report.stl.icloud`.
    static func placeholderName(_ name: String) -> String? {
        guard name.hasPrefix("."), name.hasSuffix(".icloud") else { return nil }
        let inner = name.dropFirst().dropLast(".icloud".count)
        return inner.isEmpty ? nil : String(inner)
    }

    static func isInCloudOnly(_ values: URLResourceValues) -> Bool {
        #if canImport(Darwin)
        guard values.isUbiquitousItem == true, let status = values.ubiquitousItemDownloadingStatus else { return false }
        return status == .notDownloaded
        #else
        return false
        #endif
    }
}
