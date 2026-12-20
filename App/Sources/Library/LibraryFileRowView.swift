// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// One file on a project page: Library's row, tapped as `LibraryItemActions` says (a model's
/// page, G-code's viewer, a scan in Quick Look, else Get Info), with its context menu and a
/// trailing swipe for Get Info.
struct LibraryFileRowView: View {
    let item: LibraryItem
    let store: ProjectsStore
    /// "v2 · Model · 1.2 MB", or "G-code · Bambu Lab A1 · Sliced 19 Dec · 1.2 MB": where in
    /// the project or when it was sliced, the kind and the size.
    let detail: String
    let isOpening: Bool
    let perform: (LibraryItemAction) -> Void
    /// The accent in use; swipe actions take no tint of their own.
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        let actions = LibraryItemActions(item: item, details: nil)
        Button {
            perform(actions.primary)
        } label: {
            LibraryRowView(item: item, store: store, details: nil, detail: detail, isOpening: isOpening, showsChips: false)
        }
        .tint(.primary)
        .contextMenu {
            LibraryItemMenuView(actions: actions, store: store, perform: perform)
        } preview: {
            LibraryItemPreviewView(item: item, store: store, details: nil)
        }
        .swipeActions(edge: .trailing) {
            Button {
                perform(.getInfo)
            } label: {
                Label { Text("Get Info", tableName: "Library", comment: "Project page: a file's swipe action") } icon: { Image(systemName: "info.circle") }
            }
            .tint(tintColor)
        }
    }
}
