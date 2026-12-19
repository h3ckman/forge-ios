// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// +: a new empty plate, a model from Files, a folder to read, or Discover.
struct LibraryAddMenuView: View {
    let newPlate: () -> Void
    let importModel: () -> Void
    let addFolder: () -> Void
    let findModel: () -> Void

    var body: some View {
        Menu {
            Section {
                Button("New Plate", systemImage: "square.dashed", action: newPlate)
                Button("Import a Model", systemImage: "square.and.arrow.down", action: importModel)
                    .accessibilityIdentifier("library.add.import")
                Button("Add a Folder…", systemImage: "folder.badge.plus", action: addFolder)
                    .accessibilityIdentifier("library.add.folder")
            }
            Button("Find a Model", systemImage: "sparkles", action: findModel)
        } label: {
            Label("Add", systemImage: "plus")
        }
        .accessibilityIdentifier("library.add")
    }
}

#if DEBUG
#Preview("Add · compact") {
    NavigationStack {
        Text(verbatim: "Library")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    LibraryAddMenuView(newPlate: {}, importModel: {}, addFolder: {}, findModel: {})
                }
            }
    }
}

#Preview("Add · AX5") {
    NavigationStack {
        Text(verbatim: "Library")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    LibraryAddMenuView(newPlate: {}, importModel: {}, addFolder: {}, findModel: {})
                }
            }
    }
    .dynamicTypeSize(.accessibility5)
}
#endif
