// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation

/// A `forge://` link, read (forge-ios `docs/app/navigation.md`): where a Live Activity, a
/// notification, Spotlight, Shortcuts or another app sends the person into Thingforge. Reading
/// is pure: an unknown or malformed link is nil, and `AppRouter` decides what each one opens.
///
/// - `forge://printer`, `forge://printer/<printer id>`
/// - `forge://projects`
/// - `forge://create/camera`
/// - `forge://library/project/<location id>/<relative path>`
/// - `forge://library/folder/<location id>[/<relative path>]`
/// - `forge://library/file/<location id>/<relative path>`
/// - `forge://model/<source>/<key>`
/// - `forge://settings[/<page>]`
enum AppLink: Hashable {
    /// The Printer tab.
    case printerTab
    /// One saved printer, by its record's id.
    case printer(UUID)
    /// The Library tab.
    case projects
    /// Create's camera, for a part.
    case createCamera
    /// A project's page: its folder, relative to one of Library's locations.
    case libraryProject(location: LibraryFolderID, path: String)
    /// A location, or a folder inside it.
    case libraryFolder(location: LibraryFolderID, path: String?)
    /// A model or G-code file's page.
    case libraryFile(location: LibraryFolderID, path: String)
    /// A catalog model's page.
    case model(CatalogItem.ID)
    /// Settings, at one of its pages or its root.
    case settings(SettingsRoute?)

    static let scheme = "forge"

    init?(_ url: URL) {
        guard url.scheme == Self.scheme, let host = url.host(percentEncoded: false) else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        // A relative path never climbs out of its location, and never names a folder twice.
        guard !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else { return nil }
        switch host {
        case "printer":
            switch parts.count {
            case 0: self = .printerTab
            case 1:
                guard let id = UUID(uuidString: parts[0]) else { return nil }
                self = .printer(id)
            default: return nil
            }
        case "projects":
            guard parts.isEmpty else { return nil }
            self = .projects
        case "create":
            guard parts == ["camera"] else { return nil }
            self = .createCamera
        case "library":
            guard parts.count >= 2, let location = UUID(uuidString: parts[1]) else { return nil }
            let path = parts.dropFirst(2).joined(separator: "/")
            switch parts[0] {
            case "project" where !path.isEmpty: self = .libraryProject(location: location, path: path)
            case "folder": self = .libraryFolder(location: location, path: path.isEmpty ? nil : path)
            case "file" where !path.isEmpty: self = .libraryFile(location: location, path: path)
            default: return nil
            }
        case "model":
            guard parts.count == 2 else { return nil }
            self = .model(CatalogItem.ID(source: CatalogSourceID(rawValue: parts[0]), key: parts[1]))
        case "settings":
            switch parts.count {
            case 0: self = .settings(nil)
            case 1:
                guard let page = Self.settingsPages[parts[0]] else { return nil }
                self = .settings(page)
            default: return nil
            }
        default:
            return nil
        }
    }

    /// Settings' pages a link can open, by their names in the link.
    static let settingsPages: [String: SettingsRoute] = [
        "printers": .printers, "notifications": .notifications, "ai": .ai, "ai-advanced": .aiAdvanced,
        "discover-sources": .discoverSources, "hidden": .hidden, "help": .helpPages, "problem-reports": .problemReports,
        "performance": .performance, "licenses": .licenses,
    ]
}
