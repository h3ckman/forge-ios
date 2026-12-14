// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ProjectFormat
import ProjectStore

/// Library in columns, as Files shows them on iPad (regular width only): each column one
/// folder's items; picking a folder or a project opens the next column, picking a file shows
/// its preview and facts in the last one, with Open. The newest columns that fit the width
/// show; going back a level is a tap in the leftmost column or its parent's title menu.
struct LibraryColumns<Menu: View>: View {
    let root: ProjectGroup
    let labels: LibraryLabels
    let store: ProjectsStore
    let details: [URL: ProjectDetails]
    let opener: LibraryOpener
    /// A folder's items in the View menu's order.
    let arrange: (ProjectGroup) -> [LibraryItem]
    @ViewBuilder let menu: (LibraryItem) -> Menu

    /// The picked item in each column, left to right.
    @State private var selection: [LibraryItem] = []

    static var columnWidth: CGFloat { 280 }
    static var previewWidth: CGFloat { 360 }

    var body: some View {
        GeometryReader { geometry in
            let all = columns
            let preview = selection.last.flatMap { if case .file = $0 { $0 } else { nil } }
            let room = geometry.size.width - (preview == nil ? 0 : Self.previewWidth)
            let shown = max(1, min(all.count, Int(room / Self.columnWidth)))
            let first = all.count - shown
            HStack(alignment: .top, spacing: 0) {
                ForEach(first..<all.count, id: \.self) { index in
                    column(all[index], at: index)
                        .frame(width: Self.columnWidth)
                    Divider()
                }
                if let preview {
                    NavigationStack {
                        LibraryInfoView(item: preview, store: store, opener: opener, name: nil, close: nil)
                    }
                    .frame(width: Self.previewWidth)
                }
                Spacer(minLength: 0)
            }
            .animation(.default, value: selection.map(\.id))
        }
    }

    /// The items of each column: the root's, then those of each picked folder or project.
    private var columns: [[LibraryItem]] {
        var result = [arrange(root)]
        for item in selection {
            switch item {
            case .folder(let group): result.append(arrange(group))
            case .project(let project): result.append(project.files.map { LibraryItem.file($0, in: project) })
            case .file: break
            }
        }
        return result
    }

    private func column(_ items: [LibraryItem], at index: Int) -> some View {
        List {
            ForEach(items) { item in
                let picked = index < selection.count && selection[index].id == item.id
                Button { pick(item, at: index) } label: {
                    LibraryColumnRow(item: item, store: store, name: labels.names[item.id], isOpening: opener.opening == item.id)
                }
                .buttonStyle(.plain)
                .listRowBackground(picked ? Color.accentColor.opacity(0.18) : nil)
                .contextMenu { menu(item) }
            }
        }
        .listStyle(.plain)
        .overlay {
            if items.isEmpty { Text("Empty").foregroundStyle(.secondary) }
        }
    }

    private func pick(_ item: LibraryItem, at index: Int) {
        selection = Array(selection.prefix(index)) + [item]
    }
}

/// One row of a column: a small thumbnail or folder, the name, and a chevron where it opens
/// another column.
private struct LibraryColumnRow: View {
    let item: LibraryItem
    let store: ProjectsStore
    let name: String?
    let isOpening: Bool

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            LibraryItemImage(item: item, store: store, side: 32, cornerRadius: Tokens.Radius.s)
                .frame(width: 32, height: 32)
            Text(name ?? item.displayName).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            if isOpening {
                ProgressView()
            } else if item.kindRank < 2 {
                Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .contentShape(.rect)
    }
}
