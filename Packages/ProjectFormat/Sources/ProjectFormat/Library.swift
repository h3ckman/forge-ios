// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A printable file in the projects folder: a model or sliced G-code.
public struct ProjectFile: Hashable, Sendable, Identifiable {
    public enum Kind: String, Hashable, Sendable {
        /// Sliced, ready to print (`.gcode`, `.gco`, `.bgcode`).
        case gcode
        /// A model (`.stl`, `.3mf`, `.obj`, `.step`, `.scad`, `.usdz`, …): most slice; a `.usdz`
        /// capture is for looking at.
        case model
    }

    public let url: URL
    public let kind: Kind
    /// The folder the file sits in, relative to its project or group (`""` at the top),
    /// for example `"v2_740mm_0.4nozzle_PLAplus"` or `"stl/large"`.
    public let folder: String
    /// Size in bytes, if known.
    public let size: Int64?
    public let modified: Date?
    /// The file is in iCloud but not on this device (a placeholder): reading it downloads it.
    /// Known from the folder listing, so lists can say so without touching the file.
    public let isInCloudOnly: Bool

    public var id: URL { url }
    public var name: String { url.lastPathComponent }

    public init(url: URL, kind: Kind, folder: String, size: Int64?, modified: Date?, isInCloudOnly: Bool = false) {
        self.url = url
        self.kind = kind
        self.folder = folder
        self.size = size
        self.modified = modified
        self.isInCloudOnly = isInCloudOnly
    }

    /// The kind for a file name, or `nil` if it isn't a model or G-code.
    public static func kind(forName name: String) -> Kind? {
        let ext = (name as NSString).pathExtension.lowercased()
        if gcodeExtensions.contains(ext) { return .gcode }
        if modelExtensions.contains(ext) { return .model }
        return nil
    }

    static let gcodeExtensions: Set<String> = ["gcode", "gco", "bgcode"]
    static let modelExtensions: Set<String> = ["stl", "3mf", "obj", "step", "stp", "scad", "amf", "ply", "usdz"]
}

/// A project: one thing being printed, with its models, slices, and iterations.
public struct Project: Hashable, Sendable, Identifiable {
    public let url: URL
    public let name: String
    /// Every model and G-code file in the project, ordered by folder, then name.
    public let files: [ProjectFile]
    /// The folder has a `forge.json`: Forge saved into it.
    public let isForgeProject: Bool

    public var id: URL { url }
    public var gcodeCount: Int { files.count { $0.kind == .gcode } }
    public var modelCount: Int { files.count { $0.kind == .model } }
    /// The newest modification date among its files.
    public var modified: Date? { files.compactMap(\.modified).max() }

    public init(url: URL, name: String, files: [ProjectFile], isForgeProject: Bool) {
        self.url = url
        self.name = name
        self.files = files
        self.isForgeProject = isForgeProject
    }
}

/// A folder of projects (a category), possibly with loose files of its own.
/// The projects folder itself is the root group; its loose files are "Unsorted".
public struct ProjectGroup: Hashable, Sendable, Identifiable {
    public let url: URL
    public let name: String
    public let groups: [ProjectGroup]
    public let projects: [Project]
    /// Models and G-code directly in this group that belong to no project.
    public let files: [ProjectFile]

    public var id: URL { url }

    public init(url: URL, name: String, groups: [ProjectGroup], projects: [Project], files: [ProjectFile]) {
        self.url = url
        self.name = name
        self.groups = groups
        self.projects = projects
        self.files = files
    }

    /// Every project in this group and the groups inside it.
    public var allProjects: [Project] { projects + groups.flatMap(\.allProjects) }
    /// Every loose file in this group and the groups inside it.
    public var allLooseFiles: [ProjectFile] { files + groups.flatMap(\.allLooseFiles) }
}
