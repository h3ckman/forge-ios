// SPDX-License-Identifier: AGPL-3.0-only
import ProjectStore
import SwiftUI

/// Save To (D-12 rev 6): where a save goes, shown before saving and choosable, as a menu picker
/// of the folders Library can reach, then Choose a Folder…, which adds a folder and saves there.
/// Choosing that option opens the folder picker and leaves the choice as it was. For whoever
/// saves (the plate's save, C1 and C3); it has no caller yet.
struct SaveLocationPickerView: View {
    let store: ProjectsStore
    @State private var selection: Choice = .chooseFolder
    @State private var choosing = false

    /// A folder, or Choose a Folder…, which is a tag of its own so the menu can offer it.
    enum Choice: Hashable {
        case folder(LibraryFolder.ID)
        case chooseFolder
    }

    var body: some View {
        Picker(selection: $selection) {
            ForEach(store.folders.filter(\.isReachable)) { folder in
                Label {
                    Text(folder.name)
                    Text(folder.place)
                } icon: {
                    Image(systemName: folder.isAppFolder ? FirstSaveNoteSheetView.deviceSymbol : "folder")
                }
                .tag(Choice.folder(folder.id))
            }
            Label {
                Text("Choose a Folder…", tableName: "Library", comment: "Save To: adds a folder and saves there")
            } icon: {
                Image(systemName: "folder.badge.plus")
            }
            .tag(Choice.chooseFolder)
        } label: {
            Text("Save To", tableName: "Library", comment: "Save To: the row's label")
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("library.save-to")
        .onChange(of: store.saveFolder.id, initial: true) { _, id in selection = .folder(id) }
        .onChange(of: selection) { _, choice in
            switch choice {
            case .folder(let id):
                if id != store.saveFolder.id { store.setSaveLocation(id) }
            case .chooseFolder:
                choosing = true
                selection = .folder(store.saveFolder.id)
            }
        }
        .libraryFolderPicker(isPresented: $choosing, store: store) { url in
            await store.addFolder(url, saveHere: true)
        }
    }
}
