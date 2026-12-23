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

    /// A capture with nothing else: its card says Capture.
    func isCapture(_ details: ProjectDetails?) -> Bool {
        switch self {
        case .folder: false
        case .file(let file, _): file.folder.hasPrefix(ProjectLayout.capturesFolder) || file.isUSDZ
        case .project(let project):
            !(details?.captures.isEmpty ?? true)
                && !project.files.contains { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
        }
    }

    /// One line in words: "1 model · prints in 3 h 12 m", "Capture · 3 photos · 4 sizes".
    func summary(_ details: ProjectDetails?) -> String {
        if isCapture(details), let capture = details?.captures.first {
            var parts = [String(localized: "Capture")]
            if capture.photos > 0 { parts.append(capture.photos == 1 ? String(localized: "1 photo") : String(localized: "\(capture.photos) photos")) }
            if capture.dimensions > 0 { parts.append(capture.dimensions == 1 ? String(localized: "1 size") : String(localized: "\(capture.dimensions) sizes")) }
            return parts.joined(separator: " · ")
        }
        switch self {
        case .folder(let group):
            let count = group.groups.count + group.projects.count + group.files.count
            return count == 1 ? String(localized: "1 item") : String(localized: "\(count) items")
        case .file(let file, _):
            var parts = [file.kind == .gcode ? String(localized: "G-code") : file.url.pathExtension.uppercased()]
            if let size = file.size { parts.append(size.formatted(.byteCount(style: .file))) }
            return parts.joined(separator: " · ")
        case .project(let project):
            var parts: [String] = []
            let models = project.files.count { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
            if models > 0 { parts.append(models == 1 ? String(localized: "1 model") : String(localized: "\(models) models")) }
            let newestPrint = project.files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
            if let newestPrint, let duration = details?.prints[newestPrint.url]?.duration {
                parts.append(String(localized: "prints in \(duration.formatted(.units(allowed: [.hours, .minutes], width: .narrow)))"))
            } else if project.gcodeCount > 0 {
                parts.append(project.gcodeCount == 1 ? String(localized: "1 print") : String(localized: "\(project.gcodeCount) prints"))
            } else if models > 0 {
                parts.append(String(localized: "not sliced yet"))
            }
            if let captures = details?.captures.count, captures > 0 { parts.append(captures == 1 ? String(localized: "1 capture") : String(localized: "\(captures) captures")) }
            return parts.joined(separator: " · ")
        }
    }
}
