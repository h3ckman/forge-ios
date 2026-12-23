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
