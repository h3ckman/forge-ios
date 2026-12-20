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
/// path, so it survives relaunches as long as the folder stays where it is. Its picture is the
/// cover Library's cards show (`ProjectThumbnails`).
struct ProjectEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Project", numericFormat: "\(placeholder: .int) projects")
    static let defaultQuery = ProjectEntityQuery()

    let id: String
    @Property(title: "Name") var name: String
    @Property(title: "Models") var modelCount: Int
    @Property(title: "G-code files") var gcodeCount: Int
    /// The cover's thumbnail as PNG, or nil when the project has no file Quick Look can draw.
    let thumbnail: Data?

    init(_ project: Project, thumbnail: Data? = nil) {
        id = project.url.path(percentEncoded: false)
        self.thumbnail = thumbnail
        name = project.name
        modelCount = project.modelCount
        gcodeCount = project.gcodeCount
    }

    var url: URL { URL(filePath: id, directoryHint: .isDirectory) }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(modelCount) models · \(gcodeCount) G-code",
                              image: thumbnail.map { .init(data: $0) } ?? .init(systemName: "folder"))
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.displayName = name
        set.contentDescription = String(localized: "In your Thingforge library")
        set.thumbnailData = thumbnail
        return set
    }
}

struct ProjectEntityQuery: EntityStringQuery, EnumerableEntityQuery {
    @MainActor func entities(for identifiers: [String]) async throws -> [ProjectEntity] {
        await ProjectThumbnails.entities(for: ProjectIndex.projects().filter { identifiers.contains($0.url.path(percentEncoded: false)) })
    }

    @MainActor func entities(matching string: String) async throws -> [ProjectEntity] {
        await ProjectThumbnails.entities(for: ProjectIndex.projects().filter { $0.name.localizedStandardContains(string) })
    }

    @MainActor func allEntities() async throws -> [ProjectEntity] {
        await ProjectThumbnails.entities(for: ProjectIndex.projects())
    }

    @MainActor func suggestedEntities() async throws -> [ProjectEntity] {
        let recent = await ProjectIndex.projects().sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }.prefix(10)
        return await ProjectThumbnails.entities(for: Array(recent))
    }
}
