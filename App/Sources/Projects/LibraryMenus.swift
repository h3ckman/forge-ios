// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import ProjectStore

extension LibraryFolder {
    /// Where the folder is, as Files names the place: *On My iPhone*, *iCloud Drive*, or Files
    /// for another provider.
    var place: String {
        if isAppFolder {
            return UIDevice.current.userInterfaceIdiom == .pad ? String(localized: "On My iPad") : String(localized: "On My iPhone")
        }
        let path = url.standardizedFileURL.path(percentEncoded: false)
        if path.contains("/Mobile Documents/") { return String(localized: "iCloud Drive") }
        return String(localized: "Files")
    }

    /// "On My iPhone › Thingforge".
    var placeAndName: String { "\(place) › \(name)" }
}

extension ProjectsStore {
    var saveFolder: LibraryFolder? { folders.first(where: \.isSaveLocation) ?? folders.first }

    /// The folder `url` sits in, when Library reads more than one.
    func folder(containing url: URL) -> LibraryFolder? {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        return folders
            .filter { path.hasPrefix($0.url.standardizedFileURL.path(percentEncoded: false)) }
            .max { $0.url.path().count < $1.url.path().count }
    }
}

/// Opens a folder or file in the Files app.
enum FilesApp {
    static func url(showing url: URL) -> URL? {
        var components = URLComponents()
        components.scheme = "shareddocuments"
        components.path = url.standardizedFileURL.path(percentEncoded: false)
        return components.url
    }
}

/// The title menu (`toolbarTitleMenu`, round 3 2.2): where new projects save, every folder,
/// *Add a Folder…* and *Show in Files*.
struct LibraryTitleMenu: View {
    let store: ProjectsStore
    let addFolder: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section("Save new projects to") {
            ForEach(store.folders) { folder in
                Toggle(isOn: Binding(get: { folder.id == store.saveFolder?.id }, set: { if $0 { store.setSaveLocation(folder.id) } })) {
                    Text(folder.name)
                    Text(folder.place)
                }
            }
        }
        Section {
            Button("Add a Folder…", systemImage: "folder.badge.plus", action: addFolder)
            if let folder = store.saveFolder, let url = FilesApp.url(showing: folder.url) {
                Button("Show in Files", systemImage: "folder") { openURL(url) }
            }
        }
    }
}

/// Sort and view (round 3, 2.1): sort, grid or list, and whether a project's files show as one card.
struct LibrarySortMenu: View {
    @Binding var sort: LibrarySort
    @Binding var layout: LibraryLayout
    @Binding var groupsByProject: Bool

    var body: some View {
        Menu("Sort and View", systemImage: "line.3.horizontal.decrease") {
            LibrarySortMenuItems(sort: $sort, layout: $layout, groupsByProject: $groupsByProject)
        }
    }
}

struct LibrarySortMenuItems: View {
    @Binding var sort: LibrarySort
    @Binding var layout: LibraryLayout
    @Binding var groupsByProject: Bool

    var body: some View {
        Picker("Sort By", selection: $sort) {
            ForEach(LibrarySort.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.inline)
        Picker("View", selection: $layout) {
            ForEach(LibraryLayout.allCases) { option in Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }.tag(option) }
        }
        .pickerStyle(.inline)
        Section {
            Toggle("Group by Project", isOn: $groupsByProject)
        }
    }
}

/// ＋ (round 3, 2.1 and 7.1): a new empty plate, a file from Files, or a folder.
struct LibraryAddMenu: View {
    let newPlate: () -> Void
    let importFile: () -> Void
    let addFolder: () -> Void

    var body: some View {
        Menu("Add", systemImage: "plus") {
            LibraryAddMenuItems(newPlate: newPlate, importFile: importFile, addFolder: addFolder)
        }
    }
}

struct LibraryAddMenuItems: View {
    let newPlate: () -> Void
    let importFile: () -> Void
    let addFolder: () -> Void

    var body: some View {
        Button("New Plate", systemImage: "square.3.layers.3d", action: newPlate)
        Button("Import a File", systemImage: "square.and.arrow.down", action: importFile)
        Button("Add a Folder…", systemImage: "folder.badge.plus", action: addFolder)
    }
}

extension View {
    /// The one question after the folder picker (round 3, 2.3): save new projects there, or
    /// only read it.
    func addFolderQuestion(folder: Binding<URL?>, store: ProjectsStore) -> some View {
        alert(
            Text("Save new projects in “\(folder.wrappedValue?.lastPathComponent ?? "")”?"),
            isPresented: Binding(get: { folder.wrappedValue != nil }, set: { if !$0 { folder.wrappedValue = nil } }),
            presenting: folder.wrappedValue
        ) { url in
            Button("Save Here") { Task { await store.addFolder(url, saveHere: true) } }
                .keyboardShortcut(.defaultAction)
            Button("Only Show Its Projects") { Task { await store.addFolder(url, saveHere: false) } }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its projects appear in Library either way. You can change this later from Library's title.")
        }
    }
}
