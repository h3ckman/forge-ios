// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// An item in the list or a column: the kit's `MediaRow` with a thumbnail, the name, one line
/// in words, and chips for its kind, size, date and In iCloud. A spinner trails it while it
/// opens. In a column the chips go, so the rows stay short.
struct LibraryRowView: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?
    var name: String?
    var detail: String?
    var isOpening = false
    var showsChips = true

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            MediaRow(Text(name ?? item.displayName), subtitle: Text(detail ?? item.line(details)), chips: showsChips ? chips : []) {
                thumbnail
            }
            if isOpening {
                Spacer(minLength: 0)
                ProgressView()
            }
        }
        .accessibilityIdentifier("library.row")
    }

    @ViewBuilder private var thumbnail: some View {
        if case .folder(let group) = item {
            LibraryFolderArtView(group: group, store: store)
        } else {
            LibraryThumbnail(file: item.coverFile, location: store.location(of: item.id), side: Tokens.Size.thumbnail * 1.5)
        }
    }

    private var chips: [RowChip] {
        var chips = [RowChip(id: "kind", title: Text(item.isCapture(details) ? String(localized: "Scan") : item.kindWord))]
        if let size = item.size, size > 0 {
            chips.append(RowChip(id: "size", title: Text(size, format: .byteCount(style: .file))))
        }
        if let modified = item.modified {
            chips.append(RowChip(id: "modified", title: Text(modified, format: .dateTime.day().month()), systemImage: "calendar"))
        }
        if item.files.contains(where: \.isInCloudOnly) {
            chips.append(RowChip(id: "icloud", title: Text("In iCloud"), systemImage: "icloud"))
        }
        return chips
    }
}
