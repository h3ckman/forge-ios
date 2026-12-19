// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Library in columns, as Files shows them on iPad (regular width only): each column a list of
/// one folder's items in the View menu's order; choosing a folder or a project opens the next
/// column, choosing a file shows its preview and facts in the last one. The newest columns that
/// fit the width show; the system draws the selection.
///
/// App-side until ForgeUI has it (kit gap): `CollectionLayout` has grid and list only, and
/// the system's column chevron has no SwiftUI counterpart, so rows that open a column have none.
struct LibraryColumnsView: View {
    let root: ProjectGroup
    let context: LibraryItemContext
    let opener: LibraryOpener
    /// A folder's own items in the View menu's order.
    let arrange: (ProjectGroup) -> [LibraryItem]
    /// The item chosen in each column, left to right; always one slot per column shown.
    @State private var chosen: [URL?] = [nil]
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .body) private var columnWidth = Tokens.Size.inspectorWidth * 0.9
    @ScaledMetric(relativeTo: .body) private var previewWidth = Tokens.Size.inspectorWidth * 1.1

    var body: some View {
        let (all, preview) = layout
        // A new column waits for its slot, which `normalize` adds once the choice lands.
        let columns = Array(all.prefix(chosen.count))
        let room = width - (preview == nil ? 0 : previewWidth)
        let shown = max(1, min(columns.count, Int(room / columnWidth)))
        let first = columns.count - shown
        HStack(alignment: .top, spacing: 0) {
            ForEach(first..<columns.count, id: \.self) { index in
                column(columns[index], at: index)
                    .frame(width: columnWidth)
                Divider()
            }
            if let preview {
                NavigationStack {
                    LibraryInfoView(item: preview, store: context.store, opener: opener, name: context.labels.names[preview.id],
                                    close: nil)
                }
                .frame(width: previewWidth)
            }
            Spacer(minLength: 0)
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .onChange(of: chosen) { old, new in normalize(old: old, new: new) }
        .accessibilityIdentifier("library.columns")
    }

    /// The columns' items, from the root through each chosen folder or project, and the file
    /// chosen last, if any.
    private var layout: (columns: [[LibraryItem]], preview: LibraryItem?) {
        var columns = [arrange(root)]
        for (index, url) in chosen.enumerated() where index < columns.count {
            guard let url, let item = columns[index].first(where: { $0.id == url }) else { break }
            switch item {
            case .folder(let group): columns.append(arrange(group))
            case .project(let project): columns.append(project.files.map { LibraryItem.file($0, in: project) })
            case .file: return (columns, item)
            }
        }
        return (columns, nil)
    }

    private func column(_ items: [LibraryItem], at index: Int) -> some View {
        List(selection: $chosen[index]) {
            ForEach(items) { item in
                LibraryRowView(item: item, store: context.store, details: context.details(of: item),
                               name: context.labels.names[item.id], isOpening: context.opening == item.id, showsChips: false)
                    .tag(item.id)
                    .contextMenu {
                        LibraryItemMenuView(actions: context.actions(for: item), store: context.store) { context.perform($0, item) }
                    }
            }
        }
        .listStyle(.plain)
        .overlay {
            if items.isEmpty {
                Text("Nothing Here Yet").foregroundStyle(.secondary)
            }
        }
    }

    /// A choice in one column drops the columns after it, and opens a slot for the next one
    /// when it's a folder or a project.
    private func normalize(old: [URL?], new: [URL?]) {
        let changed = zip(old, new).enumerated().first { $0.element.0 != $0.element.1 }?.offset ?? min(old.count, new.count)
        var next = Array(new.prefix(changed + 1))
        let columns = layout.columns
        if next.count < columns.count { next.append(nil) }
        if next != new { chosen = next }
    }
}
