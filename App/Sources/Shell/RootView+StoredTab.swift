// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The selected tab as the window keeps it between launches (SWIFTUI-8): a short string that
/// `@SceneStorage` can hold.
extension RootView.Section {
    /// The tab as a string: `library.folder.<id>` and `printer.<id>` for sidebar rows.
    var storageKey: String {
        switch self {
        case .discover: "discover"
        case .create: "create"
        case .projects: "projects"
        case .printer: "printer"
        case .search: "search"
        case .createPlates: "create.plates"
        case .library(.all): "library.all"
        case .library(.models): "library.models"
        case .library(.prints): "library.prints"
        case .library(.captures): "library.captures"
        case .library(.folder(let id)): "library.folder.\(id.uuidString)"
        case .savedPrinter(let id): "printer.\(id.uuidString)"
        }
    }

    /// The tab `storageKey` names; nil for an empty or unknown key.
    init?(storageKey key: String) {
        switch key {
        case "discover": self = .discover
        case "create": self = .create
        case "projects": self = .projects
        case "printer": self = .printer
        case "search": self = .search
        case "create.plates": self = .createPlates
        case "library.all": self = .library(.all)
        case "library.models": self = .library(.models)
        case "library.prints": self = .library(.prints)
        case "library.captures": self = .library(.captures)
        default:
            if let id = Self.id(in: key, after: "library.folder.") {
                self = .library(.folder(id))
            } else if let id = Self.id(in: key, after: "printer.") {
                self = .savedPrinter(id)
            } else {
                return nil
            }
        }
    }

    /// The tab to show for a kept one in this window: a sidebar row only where there's a
    /// sidebar and its folder or printer is still there, else the tab it belongs to.
    func restored(hasSidebar: Bool, printers: [UUID], folders: [LibraryFolderID]) -> Self {
        switch self {
        case .createPlates: hasSidebar ? self : .create
        case .library(.folder(let id)): hasSidebar && folders.contains(id) ? self : .projects
        case .library(.all): .projects
        case .library: hasSidebar ? self : .projects
        case .savedPrinter(let id): hasSidebar && printers.contains(id) ? self : .printer
        case .discover, .create, .projects, .printer, .search: self
        }
    }

    private static func id(in key: String, after prefix: String) -> UUID? {
        guard key.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(key.dropFirst(prefix.count)))
    }
}
