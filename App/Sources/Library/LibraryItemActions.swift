// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// What an item does when tapped, and what its context menu offers: the menu's top row (View
/// in 3D · Print… · Share, as Files' three across) and the rest (Get Info, Show in Files, Show
/// Project). A plain value built from the item and its details, so the views hold no rules
/// and the table is tested. An action an item can't take is left out, never shown disabled.
struct LibraryItemActions: Equatable {
    /// A tap: a page for a folder or project, a look for a file (decision 3), Get Info when
    /// there's nothing to look at.
    let primary: LibraryItemAction
    let top: [LibraryItemAction]
    let more: [LibraryItemAction]

    init(item: LibraryItem, details: ProjectDetails?) {
        switch item {
        case .folder(let group):
            primary = .page(.folder(group.url))
            top = []
            more = [.getInfo, .showInFiles(item.folderURL)]
        case .project(let project):
            if let file = item.soleFile(details: details) {
                let actions = Self.file(file)
                primary = actions.primary
                top = actions.top
                more = [.getInfo, .showInFiles(item.folderURL), .showProject(project.url)]
            } else {
                primary = .page(.project(project.url))
                top = Self.project(project, cover: item.coverFile)
                more = [.getInfo, .showInFiles(item.folderURL)]
            }
        case .file(let file, _):
            let actions = Self.file(file)
            primary = actions.primary
            top = actions.top
            more = [.getInfo, .showInFiles(item.folderURL)]
        }
    }

    /// A file's tap and top row, by kind.
    private static func file(_ file: ProjectFile) -> (primary: LibraryItemAction, top: [LibraryItemAction]) {
        if file.kind == .gcode {
            return (.viewIn3D(file), [.viewIn3D(file), .printSheet(file), .share([file])])
        }
        if file.isUSDZ {
            return (.viewIn3D(file), [.viewIn3D(file), .share([file])])
        }
        if file.opensOnPlate {
            return (.modelPage(file), [.viewIn3D(file), .printOnPlate([file]), .share([file])])
        }
        return (.getInfo, [.share([file])])
    }

    /// A project's top row: its cover in 3D, Print… (the plate for its models, else the print
    /// sheet for its newest G-code), and Share.
    private static func project(_ project: Project, cover: ProjectFile?) -> [LibraryItemAction] {
        var top: [LibraryItemAction] = []
        if let cover, cover.opensIn3D { top.append(.viewIn3D(cover)) }
        let models = project.files.filter { $0.opensOnPlate && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
        let newestGCode = project.files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
        if !models.isEmpty {
            top.append(.printOnPlate(models))
        } else if let newestGCode {
            top.append(.printSheet(newestGCode))
        }
        if !project.files.isEmpty { top.append(.share(project.files)) }
        return top
    }
}
