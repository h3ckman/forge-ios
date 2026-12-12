// SPDX-License-Identifier: AGPL-3.0-only
import AppIntents
import CoreSpotlight
import Foundation
import PrinterKit
import ProjectFormat

/// A saved printer, for Siri, Shortcuts and Spotlight.
struct PrinterEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Printer", numericFormat: "\(placeholder: .int) printers")
    static let defaultQuery = PrinterEntityQuery()

    let id: UUID
    @Property(title: "Name") var name: String
    @Property(title: "Address") var address: String

    init(_ record: PrinterRecord) {
        id = record.id
        name = record.name
        address = record.connection.address
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: address.isEmpty ? "Export" : "\(address)", image: .init(systemName: "printer"))
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.displayName = name
        set.contentDescription = String(localized: "Printer in Thingforge")
        set.keywords = ["printer", "3D printer"]
        return set
    }
}

struct PrinterEntityQuery: EntityStringQuery, EnumerableEntityQuery {
    @MainActor func entities(for identifiers: [UUID]) async throws -> [PrinterEntity] {
        PrinterLibrary.shared.records.filter { identifiers.contains($0.id) }.map(PrinterEntity.init)
    }

    @MainActor func entities(matching string: String) async throws -> [PrinterEntity] {
        PrinterLibrary.shared.records.filter { $0.name.localizedStandardContains(string) }.map(PrinterEntity.init)
    }

    @MainActor func allEntities() async throws -> [PrinterEntity] {
        PrinterLibrary.shared.records.map(PrinterEntity.init)
    }

    @MainActor func suggestedEntities() async throws -> [PrinterEntity] { try await allEntities() }
}

/// A project folder (forge D-12), for Siri, Shortcuts and Spotlight. Its id is the folder's
/// path, so it survives relaunches as long as the folder stays where it is.
struct ProjectEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Project", numericFormat: "\(placeholder: .int) projects")
    static let defaultQuery = ProjectEntityQuery()

    let id: String
    @Property(title: "Name") var name: String
    @Property(title: "Models") var modelCount: Int
    @Property(title: "G-code files") var gcodeCount: Int

    init(_ project: Project) {
        id = project.url.path(percentEncoded: false)
        name = project.name
        modelCount = project.modelCount
        gcodeCount = project.gcodeCount
    }

    var url: URL { URL(filePath: id, directoryHint: .isDirectory) }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(modelCount) models · \(gcodeCount) G-code", image: .init(systemName: "folder"))
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.displayName = name
        set.contentDescription = String(localized: "Project in Thingforge")
        return set
    }
}

struct ProjectEntityQuery: EntityStringQuery, EnumerableEntityQuery {
    @MainActor func entities(for identifiers: [String]) async throws -> [ProjectEntity] {
        try await allEntities().filter { identifiers.contains($0.id) }
    }

    @MainActor func entities(matching string: String) async throws -> [ProjectEntity] {
        try await allEntities().filter { $0.name.localizedStandardContains(string) }
    }

    @MainActor func allEntities() async throws -> [ProjectEntity] {
        await ProjectIndex.projects().map(ProjectEntity.init)
    }

    @MainActor func suggestedEntities() async throws -> [ProjectEntity] {
        Array(await ProjectIndex.projects().sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }.prefix(10)
            .map(ProjectEntity.init))
    }
}

/// Reads the projects folder for the intents and keeps Spotlight's copy of the printers and
/// projects current. Reads only (D-12).
@MainActor
enum ProjectIndex {
    /// The app's one store, so Spotlight and the Projects tab share a single read of the folder.
    static func projects(store: ProjectsStore = .shared) async -> [Project] {
        if case .loading = store.state { await store.refresh() }
        guard case .loaded(let root) = store.state else { return [] }
        return root.projects + root.groups.flatMap(\.allProjects)
    }

    /// Hands the printers and projects to Spotlight. Called when they may have changed.
    static func updateSpotlight(projects: [Project]? = nil) {
        let printers = PrinterLibrary.shared.records.map(PrinterEntity.init)
        Task {
            try? await CSSearchableIndex.default().indexAppEntities(printers)
            let projects = if let projects { projects } else { await Self.projects() }
            try? await CSSearchableIndex.default().indexAppEntities(projects.map(ProjectEntity.init))
        }
    }
}
