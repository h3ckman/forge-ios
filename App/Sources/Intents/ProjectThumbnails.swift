// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import UIKit

/// Project entities with their pictures, for Siri, Shortcuts and Spotlight: the cover Library's
/// cards show (`LibraryItem.coverFile`), drawn by Library's own loader (`LibraryThumbnails`),
/// so a picture Library has already drawn comes from its cache.
@MainActor
enum ProjectThumbnails {
    /// The picture's side in points: Spotlight's and Shortcuts' rows show it at about this size.
    static let side: CGFloat = 64
    /// Pictures drawn at once; Quick Look starts an extension for each file it hasn't drawn.
    static let concurrentDraws = 4

    /// Entities for `projects`, in the same order, each with its picture when one can be drawn.
    static func entities(for projects: [Project], store: ProjectsStore = .shared) async -> [ProjectEntity] {
        var thumbnails: [Int: Data] = [:]
        for start in stride(from: 0, to: projects.count, by: concurrentDraws) {
            let batch = start..<min(start + concurrentDraws, projects.count)
            // Each draw waits on Quick Look or the disk, off the main actor, so a batch draws side by side.
            let draws = batch.map { index in Task { await thumbnail(for: projects[index], store: store) } }
            for (index, draw) in zip(batch, draws) { thumbnails[index] = await draw.value }
        }
        return projects.indices.map { ProjectEntity(projects[$0], thumbnail: thumbnails[$0]) }
    }

    /// The project's cover as PNG, or nil when it has none or Quick Look can't draw it.
    static func thumbnail(for project: Project, store: ProjectsStore) async -> Data? {
        guard let cover = LibraryItem.project(project).coverFile else { return nil }
        let image = await LibraryThumbnails.shared.image(for: cover, side: side, scale: 3, in: store.location(of: project.url))
        return image?.pngData()
    }
}
