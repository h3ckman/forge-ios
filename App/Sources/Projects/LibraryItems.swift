// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import ProjectFormat
import ProjectStore

/// One card in Library: a project, or a file that belongs to no project (or, with *Group by
/// Project* off, each file of a project on its own).
enum LibraryItem: Identifiable, Hashable {
    case project(Project)
    case file(ProjectFile, in: Project?)

    var id: URL {
        switch self {
        case .project(let project): project.url
        case .file(let file, _): file.url
        }
    }

    var name: String {
        switch self {
        case .project(let project): project.name
        case .file(let file, _): file.url.deletingPathExtension().lastPathComponent
        }
    }

    var files: [ProjectFile] {
        switch self {
        case .project(let project): project.files
        case .file(let file, _): [file]
        }
    }

    var project: Project? {
        switch self {
        case .project(let project): project
        case .file(_, let project): project
        }
    }

    var modified: Date? { files.compactMap(\.modified).max() }

    /// The file whose thumbnail stands for the item: a capture's or the first model, else the
    /// newest G-code (its own preview).
    var coverFile: ProjectFile? {
        let models = files.filter { $0.kind == .model }
        if let capture = models.first(where: { $0.folder.hasPrefix(ProjectLayout.capturesFolder) }) { return capture }
        if let model = models.first { return model }
        return files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
    }
}

/// The scopes under Library's search field (round 3, 2.1), also what the iPad sidebar picks.
enum LibraryScope: String, CaseIterable, Identifiable {
    case all, models, prints, captures
    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .models: "Models"
        case .prints: "Prints"
        case .captures: "Captures"
        }
    }
}

enum LibrarySort: String, CaseIterable, Identifiable {
    case lastTouched, name, dateAdded
    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .lastTouched: "Last Touched"
        case .name: "Name"
        case .dateAdded: "Date Added"
        }
    }
}

enum LibraryLayout: String, CaseIterable, Identifiable {
    case grid, list
    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .grid: "Grid"
        case .list: "List"
        }
    }

    var systemImage: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .list: "list.bullet"
        }
    }
}

/// What Library shows for one arrangement of the library: the cards, filtered, searched and sorted.
struct LibraryContents {
    var library: ProjectGroup
    var scope: LibraryScope = .all
    var query = ""
    var sort: LibrarySort = .lastTouched
    var groupsByProject = true
    /// Only what's inside this folder (the iPad sidebar's folder rows).
    var folder: URL?
    var details: [URL: ProjectDetails] = [:]

    var items: [LibraryItem] {
        let projects = library.allProjects.filter(inFolder)
        let loose = library.allLooseFiles.filter { inFolder($0.url) }
        var items: [LibraryItem] = groupsByProject
            ? projects.map(LibraryItem.project)
            : projects.flatMap { project in project.files.map { LibraryItem.file($0, in: project) } }
        items += loose.map { LibraryItem.file($0, in: nil) }
        return items.filter(inScope).filter(matches).sorted(by: order)
    }

    private func inFolder(_ project: Project) -> Bool { inFolder(project.url) }

    private func inFolder(_ url: URL) -> Bool {
        guard let folder else { return true }
        return url.standardizedFileURL.path(percentEncoded: false)
            .hasPrefix(folder.standardizedFileURL.path(percentEncoded: false))
    }

    private func inScope(_ item: LibraryItem) -> Bool {
        switch scope {
        case .all: true
        case .models: item.files.contains { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
        case .prints: item.files.contains { $0.kind == .gcode }
        case .captures:
            switch item {
            case .project(let project): details[project.url].map { !$0.captures.isEmpty } ?? false
            case .file(let file, _): file.folder.hasPrefix(ProjectLayout.capturesFolder)
            }
        }
    }

    private func matches(_ item: LibraryItem) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return item.name.localizedStandardContains(query) || item.files.contains { $0.name.localizedStandardContains(query) }
            || (item.project.flatMap { details[$0.url] }?.captures.contains { $0.description.localizedStandardContains(query) } ?? false)
    }

    private func order(_ a: LibraryItem, _ b: LibraryItem) -> Bool {
        switch sort {
        case .name:
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        case .lastTouched:
            return newerFirst(a.modified, b.modified, a, b)
        case .dateAdded:
            return newerFirst(added(a), added(b), a, b)
        }
    }

    private func added(_ item: LibraryItem) -> Date? {
        if case .project(let project) = item, let created = details[project.url]?.created { return created }
        return item.files.compactMap(\.modified).min()
    }

    private func newerFirst(_ da: Date?, _ db: Date?, _ a: LibraryItem, _ b: LibraryItem) -> Bool {
        let (da, db) = (da ?? .distantPast, db ?? .distantPast)
        if da != db { return da > db }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}

/// What a project page and a card say beyond the file list: its captures and the records
/// written beside each slice. Read from small JSON files that are on the device; an iCloud
/// placeholder is left alone rather than downloaded for a summary.
struct ProjectDetails: Equatable, Sendable {
    struct Capture: Equatable, Sendable, Identifiable {
        let id: URL
        let description: String
        let photos: Int
        let dimensions: Int
        let created: Date
    }

    /// From `slice.json` beside a G-code file.
    struct Print: Equatable, Sendable {
        let created: Date?
        let duration: Duration?
        let grams: Double?
        let printer: String?
    }

    var created: Date?
    var captures: [Capture] = []
    /// Keyed by the G-code file.
    var prints: [URL: Print] = [:]
}

/// Reads `ProjectDetails` for the projects on screen, once per project and modification.
@MainActor @Observable
final class LibraryDetails {
    static let shared = LibraryDetails()

    private(set) var details: [URL: ProjectDetails] = [:]
    private var read: [URL: Date] = [:]

    /// Reads what's new; `location` gives the security scope that reaches each project.
    func load(_ projects: [Project], location: (URL) -> ProjectLocation) async {
        let wanted = projects.filter { read[$0.url] != ($0.modified ?? .distantPast) }
        guard !wanted.isEmpty else { return }
        for project in wanted { read[project.url] = project.modified ?? .distantPast }
        let jobs = wanted.map { (project: $0, location: location($0.url)) }
        let found = await Task.detached(priority: .utility) {
            jobs.map { job in (job.project.url, FolderAccess.withAccess(to: job.location) { Self.read(job.project) }) }
        }.value
        for (url, detail) in found { details[url] = detail }
    }

    nonisolated static func read(_ project: Project) -> ProjectDetails {
        let fm = FileManager.default
        var result = ProjectDetails()
        result.created = (try? project.url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
        let forge = project.url.appendingPathComponent(ProjectLayout.forgeFileName)
        if let data = smallFile(forge), let file = try? JSONDecoder.forge.decode(ForgeProjectFile.self, from: data) {
            result.created = file.created
        }

        let captures = project.url.appendingPathComponent(ProjectLayout.capturesFolder, isDirectory: true)
        let folders = (try? fm.contentsOfDirectory(at: captures, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        for folder in folders {
            let file = folder.appendingPathComponent(CaptureRecord.fileName)
            guard let data = smallFile(file), let record = try? JSONDecoder.forge.decode(CaptureRecord.self, from: data) else { continue }
            result.captures.append(.init(id: folder, description: record.description, photos: record.photos.count,
                                         dimensions: record.dimensions.count { $0.best != nil }, created: record.created))
        }
        result.captures.sort { $0.created > $1.created }

        for gcode in project.files where gcode.kind == .gcode {
            let file = gcode.url.deletingLastPathComponent().appendingPathComponent("slice.json")
            guard let data = smallFile(file), let record = try? JSONDecoder.forge.decode(SliceSummary.self, from: data) else { continue }
            guard record.gcode == nil || record.gcode == gcode.name else { continue }
            result.prints[gcode.url] = .init(created: record.created, duration: record.estimate?.durationSeconds.map { .seconds($0) },
                                             grams: record.estimate?.filamentGrams, printer: record.printer?.name)
        }
        return result
    }

    /// The bytes of a small file that is on this device; `nil` for a placeholder or a big file.
    private nonisolated static func smallFile(_ url: URL) -> Data? {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]),
              (values.fileSize ?? 0) < 1_000_000 else { return nil }
        if values.isUbiquitousItem == true, values.ubiquitousItemDownloadingStatus == .notDownloaded { return nil }
        return try? Data(contentsOf: url)
    }

    /// The part of `slice.json` a print record shows.
    private struct SliceSummary: Decodable {
        struct Estimate: Decodable { var durationSeconds: Double?; var filamentGrams: Double? }
        struct Printer: Decodable { var name: String? }
        var created: Date?
        var estimate: Estimate?
        var printer: Printer?
        var gcode: String?
    }
}
