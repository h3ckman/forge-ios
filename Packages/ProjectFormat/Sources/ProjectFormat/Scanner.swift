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
    /// Scans `root` and everything under it. Hidden files, `__MACOSX`, and symbolic links
    /// are skipped. Throws only if `root` itself can't be read.
    public static func scan(root: URL) throws -> ProjectGroup {
        let fm = FileManager.default
        _ = try fm.contentsOfDirectory(atPath: root.path)  // surface an unreadable root
        let node = Node.read(root, fileManager: fm)
        let children = node.subfolders.compactMap { classify($0) }
        return ProjectGroup(
            url: root,
            name: root.lastPathComponent,
            groups: children.compactMap(\.group).sorted(by: nameOrder),
            projects: children.compactMap(\.project).sorted(by: nameOrder),
            files: files(of: node, relativeTo: node)
        )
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

    private enum Classified {
        case project(Project)
        case group(ProjectGroup)
        var project: Project? { if case .project(let p) = self { p } else { nil } }
        var group: ProjectGroup? { if case .group(let g) = self { g } else { nil } }
    }

    private static func classify(_ node: Node) -> Classified? {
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
    private static func files(of node: Node, relativeTo base: Node) -> [ProjectFile] {
        let folder = relativePath(of: node.url, in: base.url)
        let own = node.files.map {
            ProjectFile(url: $0.url, kind: $0.kind, folder: folder, size: $0.size, modified: $0.modified)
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

    private static func nameOrder<T: Identifiable>(_ a: T, _ b: T) -> Bool where T.ID == URL {
        a.id.lastPathComponent.compare(b.id.lastPathComponent, options: [.caseInsensitive, .numeric]) == .orderedAscending
    }

    private static func fileOrder(_ a: ProjectFile, _ b: ProjectFile) -> Bool {
        if a.folder != b.folder {
            return a.folder.compare(b.folder, options: [.caseInsensitive, .numeric]) == .orderedAscending
        }
        return a.name.compare(b.name, options: [.caseInsensitive, .numeric]) == .orderedAscending
    }
}

// MARK: - The folder tree, read once

/// One folder as read from disk: its printable files and its subfolders.
private struct Node {
    struct File { let url: URL; let kind: ProjectFile.Kind; let size: Int64?; let modified: Date? }

    let url: URL
    let files: [File]
    let subfolders: [Node]
    let hasForgeFile: Bool
    /// Models anywhere in this folder or below.
    let containsModels: Bool
    /// Models or G-code anywhere in this folder or below.
    let containsPrintables: Bool

    var name: String { url.lastPathComponent }

    static let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]

    static func read(_ url: URL, fileManager fm: FileManager) -> Node {
        let entries = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        var files: [File] = []
        var subfolders: [Node] = []
        var hasForgeFile = false
        for entry in entries {
            let name = entry.lastPathComponent
            if name.hasPrefix(".") || name == "__MACOSX" { continue }
            let values = try? entry.resourceValues(forKeys: Set(keys))
            if values?.isSymbolicLink == true { continue }  // no cycles, no surprises
            if values?.isDirectory == true {
                let isCheckout = ProjectScanner.codeCheckoutMarkers.contains {
                    fm.fileExists(atPath: entry.appendingPathComponent($0).path)
                }
                if !isCheckout { subfolders.append(read(entry, fileManager: fm)) }
            } else if name == "forge.json" {
                hasForgeFile = true
            } else if let kind = ProjectFile.kind(forName: name) {
                files.append(File(url: entry, kind: kind, size: values?.fileSize.map(Int64.init), modified: values?.contentModificationDate))
            }
        }
        let containsModels = files.contains { $0.kind == .model } || subfolders.contains(where: \.containsModels)
        let containsPrintables = !files.isEmpty || subfolders.contains(where: \.containsPrintables)
        return Node(url: url, files: files, subfolders: subfolders, hasForgeFile: hasForgeFile,
                    containsModels: containsModels, containsPrintables: containsPrintables)
    }
}
