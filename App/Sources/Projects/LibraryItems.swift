// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import ProjectFormat
import ProjectStore
import ModelViewer

/// One item in Library: a folder, a project, or a file that belongs to no project (or, with
/// *Group by Project* off, each file of a project on its own).
enum LibraryItem: Identifiable, Hashable {
    case folder(ProjectGroup)
    case project(Project)
    case file(ProjectFile, in: Project?)

    var id: URL {
        switch self {
        case .folder(let group): group.url
        case .project(let project): project.url
        case .file(let file, _): file.url
        }
    }

    var name: String {
        switch self {
        case .folder(let group): group.name
        case .project(let project): project.name
        case .file(let file, _): file.url.deletingPathExtension().lastPathComponent
        }
    }

    /// The project's files, or the file; a folder's are in its pages.
    var files: [ProjectFile] {
        switch self {
        case .folder: []
        case .project(let project): project.files
        case .file(let file, _): [file]
        }
    }

    var project: Project? {
        switch self {
        case .folder: nil
        case .project(let project): project
        case .file(_, let project): project
        }
    }

    var modified: Date? {
        switch self {
        case .folder(let group): (group.allProjects.compactMap(\.modified) + group.allLooseFiles.compactMap(\.modified)).max()
        default: files.compactMap(\.modified).max()
        }
    }

    /// Bytes on disk, for sorting by size: a project's files together; `nil` for a folder.
    var size: Int64? {
        switch self {
        case .folder: nil
        default: files.compactMap(\.size).reduce(0, +)
        }
    }

    /// The file whose thumbnail stands for the item: a capture's or the first model, else the
    /// newest G-code (its own preview).
    var coverFile: ProjectFile? {
        let models = files.filter { $0.kind == .model }
        if let capture = models.first(where: { $0.folder.hasPrefix(ProjectLayout.capturesFolder) }) { return capture }
        if let model = models.first { return model }
        return files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
    }

    /// The one file a project is, when it has just one that opens in 3D and no captures: a
    /// tap opens it straight away, as it opens a loose file (forge-ios#227).
    func soleFile(details: ProjectDetails?) -> ProjectFile? {
        guard case .project(let project) = self, details?.captures.isEmpty ?? true,
              project.files.count == 1, let file = project.files.first, file.opensIn3D else { return nil }
        return file
    }

    /// For *Sort by Kind*: folders, projects, models, then prints.
    var kindRank: Int {
        switch self {
        case .folder: 0
        case .project: 1
        case .file(let file, _): file.kind == .model ? 2 : 3
        }
    }
}

/// A page of Library's navigation stack: a folder or a project's page by its URL (read from
/// the store each time, so a re-read updates it), or one kind across Library.
enum LibraryPage: Hashable {
    case folder(URL)
    case project(URL)
    case kind(LibraryScope)
}

/// The kinds under Library's search field (round 3, 2.1), also what the iPad sidebar picks.
enum LibraryScope: String, CaseIterable, Identifiable {
    case all, models, prints, captures
    var id: Self { self }
}

enum LibrarySort: String, CaseIterable, Identifiable {
    case name, lastTouched, dateAdded, kind, size
    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .name: "Name"
        case .lastTouched: "Date Modified"
        case .dateAdded: "Date Added"
        case .kind: "Kind"
        case .size: "Size"
        }
    }
}

enum LibraryLayout: String, CaseIterable, Identifiable {
    case grid, list, columns
    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .grid: "Icons"
        case .list: "List"
        case .columns: "Columns"
        }
    }

    var systemImage: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .list: "list.bullet"
        case .columns: "rectangle.split.3x1"
        }
    }
}

/// What Library shows for one folder: its own folders, projects and loose files (browsing),
/// or everything inside it (*Show Everything Inside*, a search, a sidebar kind), filtered,
/// searched and sorted.
struct LibraryContents {
    var library: ProjectGroup
    var scope: LibraryScope = .all
    var query = ""
    var sort: LibrarySort = .lastTouched
    var groupsByProject = true
    /// Only what's inside this folder (and below).
    var folder: URL?
    var details: [URL: ProjectDetails] = [:]
    /// Everything inside the folder as one list; otherwise its own items, folders included.
    var flattens = true
    var foldersFirst = true

    /// Showing everything inside: flattened, or a search or a kind narrows it.
    var isFlat: Bool { flattens || scope != .all || !trimmedQuery.isEmpty }

    var items: [LibraryItem] {
        var items: [LibraryItem]
        if isFlat {
            let projects = library.allProjects.filter { inFolder($0.url) }
            let loose = library.allLooseFiles.filter { inFolder($0.url) }
            items = groupsByProject
                ? projects.map(LibraryItem.project)
                : projects.flatMap { project in project.files.map { LibraryItem.file($0, in: project) } }
            items += loose.map { LibraryItem.file($0, in: nil) }
        } else {
            items = library.groups.map(LibraryItem.folder) + library.projects.map(LibraryItem.project)
                + library.files.map { LibraryItem.file($0, in: nil) }
        }
        return items.filter(inScope).filter(matches).sorted(by: order)
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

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
            case .folder: false
            case .project(let project): details[project.url].map { !$0.captures.isEmpty } ?? false
            case .file(let file, _): file.folder.hasPrefix(ProjectLayout.capturesFolder) || file.isUSDZ
            }
        }
    }

    private func matches(_ item: LibraryItem) -> Bool {
        let query = trimmedQuery
        guard !query.isEmpty else { return true }
        return item.name.localizedStandardContains(query) || item.files.contains { $0.name.localizedStandardContains(query) }
            || (item.project.flatMap { details[$0.url] }?.captures.contains { $0.description.localizedStandardContains(query) } ?? false)
    }

    private func order(_ a: LibraryItem, _ b: LibraryItem) -> Bool {
        if foldersFirst, (a.kindRank == 0) != (b.kindRank == 0) { return a.kindRank == 0 }
        switch sort {
        case .name:
            return byName(a, b)
        case .lastTouched:
            return newerFirst(a.modified, b.modified, a, b)
        case .dateAdded:
            return newerFirst(added(a), added(b), a, b)
        case .kind:
            return a.kindRank != b.kindRank ? a.kindRank < b.kindRank : byName(a, b)
        case .size:
            let (sa, sb) = (a.size ?? -1, b.size ?? -1)
            return sa != sb ? sa > sb : byName(a, b)
        }
    }

    private func byName(_ a: LibraryItem, _ b: LibraryItem) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }

    private func added(_ item: LibraryItem) -> Date? {
        if case .project(let project) = item, let created = details[project.url]?.created { return created }
        if case .folder = item { return item.modified }
        return item.files.compactMap(\.modified).min()
    }

    private func newerFirst(_ da: Date?, _ db: Date?, _ a: LibraryItem, _ b: LibraryItem) -> Bool {
        let (da, db) = (da ?? .distantPast, db ?? .distantPast)
        if da != db { return da > db }
        return byName(a, b)
    }
}

extension ProjectFile {
    /// The plate opens it (STL, 3MF, OBJ).
    var opensOnPlate: Bool { kind == .model && MeshImport.supportedExtensions.contains(url.pathExtension.lowercased()) }
    /// A USDZ capture, shown in Quick Look.
    var isUSDZ: Bool { url.pathExtension.lowercased() == "usdz" }
    /// Library can show it in 3D: on the plate, in the G-code viewer, or in Quick Look.
    var opensIn3D: Bool { opensOnPlate || kind == .gcode || isUSDZ }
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
        /// The first photo, which pictures a capture that has no model yet.
        var cover: URL?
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
    /// The project holds a capture, even one that can't be read or is only in iCloud.
    var holdsCapture = false
    /// Keyed by the G-code file.
    var prints: [URL: Print] = [:]
}

/// Reads `ProjectDetails` for the projects on screen, once per project and modification.
@MainActor @Observable
final class LibraryDetails {
    static let shared = LibraryDetails()

    private(set) var details: [URL: ProjectDetails] = [:]
    private var read: [URL: Date] = [:]
    /// Each project's latest read, by number: one that ends after a later one began is dropped.
    @ObservationIgnored private var latest: [URL: Int] = [:]
    @ObservationIgnored private var reads = 0
    /// Each project as it was last read, to read again after a save into it.
    private var known: [URL: (project: Project, location: ProjectLocation)] = [:]
    @ObservationIgnored private var updateObserver: (any NSObjectProtocol)?
    /// Reads one project's files, off the main actor.
    private let reader: @Sendable (Project) -> ProjectDetails

    init(reader: @escaping @Sendable (Project) -> ProjectDetails = LibraryDetails.read) {
        self.reader = reader
        // A save into a capture changes none of the project's own files, so not its date either.
        updateObserver = NotificationCenter.default.addObserver(forName: ProjectWriter.didUpdateProject, object: nil, queue: .main) { [weak self] note in
            let url = note.object as? URL
            MainActor.assumeIsolated { self?.didUpdate(url) }
        }
    }

    private func didUpdate(_ url: URL?) {
        guard let url, let (project, location) = known[url] else { return }
        Task { await load([project], afresh: true) { _ in location } }
    }

    /// Reads what's new, or all of `projects` when `afresh`; `location` gives the security scope
    /// that reaches each project.
    func load(_ projects: [Project], afresh: Bool = false, location: (URL) -> ProjectLocation) async {
        let wanted = afresh ? projects : projects.filter { read[$0.url] != ($0.modified ?? .distantPast) }
        guard !wanted.isEmpty else { return }
        reads += 1
        let number = reads
        for project in wanted {
            read[project.url] = project.modified ?? .distantPast
            latest[project.url] = number
        }
        let jobs = wanted.map { (project: $0, location: location($0.url)) }
        for job in jobs { known[job.project.url] = job }
        let found = await Task.detached(priority: .utility) { [reader] in
            jobs.map { job in (job.project, FolderAccess.withAccess(to: job.location) { reader(job.project) }) }
        }.value
        // The same details again would redraw every view that shows them.
        for (project, detail) in found where latest[project.url] == number && details[project.url] != detail {
            details[project.url] = detail
        }
    }

    nonisolated static func read(_ project: Project) -> ProjectDetails {
        let fm = FileManager.default
        var result = ProjectDetails()
        result.created = (try? project.url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
        let forge = project.url.appendingPathComponent(ProjectLayout.forgeFileName)
        if let data = smallFile(forge), let file = try? JSONDecoder.forge.decode(ForgeProjectFile.self, from: data) {
            result.created = file.created
        }

        result.holdsCapture = SavedCapture.exists(in: project.url)
        let captures = project.url.appendingPathComponent(ProjectLayout.capturesFolder, isDirectory: true)
        let folders = (try? fm.contentsOfDirectory(at: captures, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        for folder in folders {
            let file = folder.appendingPathComponent(CaptureRecord.fileName)
            guard let data = smallFile(file), let record = try? JSONDecoder.forge.decode(CaptureRecord.self, from: data) else { continue }
            result.captures.append(.init(id: folder, description: record.description, photos: record.photos.count,
                                         dimensions: record.dimensions.count { $0.best != nil }, created: record.created,
                                         cover: record.photos.first.map { folder.appendingPathComponent($0.file) }))
        }
        result.captures.sort { $0.created > $1.created }

        for gcode in project.files where gcode.kind == .gcode {
            let file = gcode.url.deletingLastPathComponent().appendingPathComponent(SliceRecord.fileName)
            guard let data = smallFile(file), let record = try? JSONDecoder.forge.decode(SliceSummary.self, from: data) else { continue }
            guard record.gcode == nil || record.gcode == gcode.name else { continue }
            result.prints[gcode.url] = .init(created: record.created, duration: record.estimate?.durationSeconds.map { .seconds($0) },
                                             grams: record.estimate?.filamentGrams, printer: record.printer?.name)
        }
        return result
    }

    /// The bytes of a small file that is on this device; `nil` for a placeholder or a big file.
    nonisolated static func smallFile(_ url: URL) -> Data? {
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
