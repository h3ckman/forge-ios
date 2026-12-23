// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ProjectFormat
import ProjectStore

/// Names and second lines for the folders at Library's root (its locations): as Files names
/// them, with where they are and whether new projects save there.
struct LibraryLabels {
    var names: [URL: String] = [:]
    var details: [URL: String] = [:]
}

extension LibraryItem {
    /// The folder Files opens for *Show in Files*: the folder or project itself, or a file's folder.
    var folderURL: URL {
        switch self {
        case .folder(let group): group.url
        case .project(let project): project.url
        case .file(let file, _): file.url.deletingLastPathComponent()
        }
    }
}
