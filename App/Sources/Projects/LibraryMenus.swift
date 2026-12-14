// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ProjectStore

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
                Toggle(isOn: Binding(get: { folder.id == store.saveFolder.id }, set: { if $0 { store.setSaveLocation(folder.id) } })) {
                    Text(folder.name)
                    Text(folder.place)
                }
            }
        }
        Section {
            Button("Add a Folder…", systemImage: "folder.badge.plus", action: addFolder)
            if let url = FilesApp.url(showing: store.saveFolder.url) {
                Button("Show in Files", systemImage: "folder") { openURL(url) }
            }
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
            Text("It appears in Library either way. You can change this later from Library's title.")
        }
    }
}
