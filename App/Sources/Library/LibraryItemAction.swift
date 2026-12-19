// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// One thing Library can do with an item. Nothing here renames, moves or deletes the person's
/// files (forge D-12).
enum LibraryItemAction: Hashable {
    /// A folder's or a project's page.
    case page(LibraryPage)
    /// A model's page (D1).
    case modelPage(ProjectFile)
    /// Looks at a file: a model in the 3D cover, G-code in the toolpath viewer, a scan in Quick Look.
    case viewIn3D(ProjectFile)
    /// Puts a model on the plate; with several, a menu of them.
    case printOnPlate([ProjectFile])
    /// The print sheet for a G-code file.
    case printSheet(ProjectFile)
    /// The files, shared as copies.
    case share([ProjectFile])
    case getInfo
    /// Opens the Files app at a folder.
    case showInFiles(URL)
    /// The page of the project a one-file project opens as (forge-ios#227).
    case showProject(URL)

    var title: LocalizedStringResource {
        switch self {
        case .page: "Show Page"
        case .modelPage: "Show Model"
        case .viewIn3D: "View in 3D"
        case .printOnPlate, .printSheet: "Print…"
        case .share: "Share"
        case .getInfo: "Get Info"
        case .showInFiles: "Show in Files"
        case .showProject: "Show Project"
        }
    }

    var systemImage: String {
        switch self {
        case .page, .modelPage: "arrow.up.forward.square"
        case .viewIn3D: "rotate.3d"
        case .printOnPlate, .printSheet: "printer"
        case .share: "square.and.arrow.up"
        case .getInfo: "info.circle"
        case .showInFiles: "folder"
        case .showProject: "folder"
        }
    }

    /// A dotted id for UI tests (SWIFT-9).
    var accessibilityID: String {
        switch self {
        case .page: "library.item.page"
        case .modelPage: "library.item.model-page"
        case .viewIn3D: "library.item.view-3d"
        case .printOnPlate, .printSheet: "library.item.print"
        case .share: "library.item.share"
        case .getInfo: "library.item.info"
        case .showInFiles: "library.item.show-in-files"
        case .showProject: "library.item.show-project"
        }
    }
}
