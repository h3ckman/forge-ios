// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ProjectFormat
import ProjectStore
import ForgeUI

extension LibraryScope {
    /// A sidebar kind as a scope.
    init?(_ filter: LibraryFilter) {
        switch filter {
        case .models: self = .models
        case .prints: self = .prints
        case .captures: self = .captures
        case .all, .folder: return nil
        }
    }
}

/// Library's one file picker, for a folder to add or files to import. What it picks is kept
/// apart from whether it shows: SwiftUI sets `isPresented` to false before it calls the
/// completion, so the completion can't tell the two kinds apart by that (forge-ios#176).
struct LibraryPicker {
    enum Kind { case folder, file }
    enum Outcome: Equatable {
        case addFolder(URL)
        case importFiles([URL])
        case nothing
    }

    static let importTypes: [UTType] = ["stl", "3mf", "obj", "step", "stp", "gcode", "bgcode", "gco"]
        .compactMap { UTType(filenameExtension: $0) }

    private(set) var kind = Kind.file
    var isPresented = false

    mutating func show(_ kind: Kind) {
        self.kind = kind
        isPresented = true
    }

    var allowedContentTypes: [UTType] { kind == .folder ? [.folder] : Self.importTypes }
    var allowsMultipleSelection: Bool { kind == .file }

    /// What to do with what was picked.
    func outcome(of result: Result<[URL], any Error>) -> Outcome {
        guard case .success(let urls) = result, let first = urls.first else { return .nothing }
        return kind == .folder ? .addFolder(first) : .importFiles(urls)
    }
}

extension ProjectGroup {
    var isEmpty: Bool { groups.isEmpty && projects.isEmpty && files.isEmpty }
}

extension LibraryItem {
    /// The name in lists and columns: a file's with its extension.
    var displayName: String {
        if case .file(let file, _) = self { return file.name }
        return name
    }

    /// A scan with nothing else: its card says Scan.
    func isCapture(_ details: ProjectDetails?) -> Bool {
        switch self {
        case .folder: false
        case .file(let file, _): file.folder.hasPrefix(ProjectLayout.capturesFolder) || file.isUSDZ
        case .project(let project):
            !(details?.captures.isEmpty ?? true)
                && !project.files.contains { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
        }
    }
}
