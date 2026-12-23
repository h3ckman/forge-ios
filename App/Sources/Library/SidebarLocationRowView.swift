// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// One of Library's locations in the iPad sidebar: the folder (the device for the app's own),
/// its name, and "Saving here" under the one new projects save to.
struct SidebarLocationRowView: View {
    let folder: SidebarFolder

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 0) {
                Text(folder.name)
                if folder.isSaveLocation {
                    Text("Saving here", tableName: "Library", comment: "iPad sidebar: under the location new projects save to")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: folder.id == SidebarFolder.appFolderID ? FirstSaveNoteSheetView.deviceSymbol : "folder")
        }
    }
}
