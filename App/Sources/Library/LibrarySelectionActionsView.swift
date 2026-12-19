// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import SwiftUI

/// Select mode's bottom bar (UI-12): Share the selected items' files as copies (folders add
/// nothing), and Show in Files for one item, since Files shows one folder. Nothing else: Library
/// never removes the person's files (forge D-12).
struct LibrarySelectionActionsView: View {
    let selected: [LibraryItem]
    let store: ProjectsStore
    let showInFiles: (URL) -> Void

    var body: some View {
        let files = selected.flatMap(\.files)
        ShareLink(items: LibraryFileTransfer.of(files, store: store)) { transfer in
            SharePreview(transfer.name, image: Image(systemName: transfer.systemImage))
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }
        .disabled(files.isEmpty)
        .accessibilityIdentifier("library.select.share")
        Spacer()
        Button("Show in Files", systemImage: "folder") {
            if let item = selected.first { showInFiles(item.folderURL) }
        }
        .disabled(selected.count != 1)
        .accessibilityIdentifier("library.select.show-in-files")
    }
}
