// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// One run of a browser's items: Folders, then Files, when a folder is browsed with Folders
/// First; one untitled run otherwise.
struct LibraryBrowserSection: Identifiable {
    let id: String
    let title: LocalizedStringResource?
    let items: [LibraryItem]

    /// The items split into Folders and Files when both are there and `splits`; else one run.
    static func sections(of items: [LibraryItem], splits: Bool) -> [LibraryBrowserSection] {
        let folders = items.filter { if case .folder = $0 { true } else { false } }
        guard splits, !folders.isEmpty, folders.count < items.count else {
            return [LibraryBrowserSection(id: "all", title: nil, items: items)]
        }
        let files = items.filter { if case .folder = $0 { false } else { true } }
        return [LibraryBrowserSection(id: "folders", title: "Folders", items: folders),
                LibraryBrowserSection(id: "files", title: "Files", items: files)]
    }
}
