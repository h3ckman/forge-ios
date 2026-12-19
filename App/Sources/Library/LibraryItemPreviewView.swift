// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// The larger picture over an item's context menu (SWIFTUI-35): its thumbnail at 4:3, the name
/// and its line.
struct LibraryItemPreviewView: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?
    var name: String?
    private let width = Tokens.Size.inspectorWidth

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Group {
                if case .folder(let group) = item {
                    LibraryFolderArtView(group: group, store: store)
                } else {
                    LibraryThumbnail(file: item.coverFile, location: store.location(of: item.id), side: width)
                }
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(name ?? item.displayName).font(.headline).lineLimit(2)
                Text(item.line(details)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(width: width)
    }
}
