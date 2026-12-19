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

    /// The glossary's verbs, in the Shared table: Library's menus and buttons, and Search's
    /// Library rows.
    var title: LocalizedStringResource {
        switch self {
        case .page: LocalizedStringResource("Show Page", table: "Shared", comment: "A Library item's action: opens its page")
        case .modelPage: LocalizedStringResource("Show Model", table: "Shared", comment: "A Library item's action: opens the model's page")
        case .viewIn3D: LocalizedStringResource("View in 3D", table: "Shared", comment: "An action that only looks: opens the 3D viewer")
        case .printOnPlate, .printSheet:
            LocalizedStringResource("Print…", table: "Shared", comment: "An action that leads to printing: the plate for a model, the print sheet for G-code")
        case .share: LocalizedStringResource("Share", table: "Shared", comment: "A Library item's action: the share sheet")
        case .getInfo: LocalizedStringResource("Get Info", table: "Shared", comment: "A Library item's action: shows its info")
        case .showInFiles: LocalizedStringResource("Show in Files", table: "Shared", comment: "A Library item's action: opens the Files app at it")
        case .showProject: LocalizedStringResource("Show Project", table: "Shared", comment: "A Library item's action: opens the project it's in")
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
