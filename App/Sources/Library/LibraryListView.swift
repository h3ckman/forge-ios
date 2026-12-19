// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Library as a list: rows in sections (Folders, then Files), the page's header and footer as
/// rows of their own. A folder or a project is a link with the system's chevron; a file is a
/// button that looks at it; a trailing swipe gets its info. In select mode the list's own
/// checks select.
///
/// App-side until ForgeUI has it (kit gap): `CollectionBrowser` has no sections and no
/// per-item activation.
struct LibraryListView<Header: View, Footer: View>: View {
    let sections: [LibraryBrowserSection]
    let context: LibraryItemContext
    let isSelecting: Bool
    @Binding var selection: Set<URL>
    @ViewBuilder let header: Header
    @ViewBuilder let footer: Footer
    /// The accent in use; swipe actions take no tint of their own.
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        List(selection: $selection) {
            header.listRowSeparator(.hidden)
            ForEach(sections) { section in
                Section {
                    ForEach(section.items) { row($0) }
                } header: {
                    if let title = section.title { Text(title) }
                }
            }
            footer.listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .accessibilityIdentifier("library.list")
    }

    private func row(_ item: LibraryItem) -> some View {
        let actions = context.actions(for: item)
        let row = LibraryRowView(item: item, store: context.store, details: context.details(of: item),
                                 name: context.labels.names[item.id], detail: context.labels.details[item.id],
                                 isOpening: context.opening == item.id)
        return Group {
            if isSelecting {
                row
            } else if case .page(let page) = actions.primary {
                NavigationLink(value: page) { row }
            } else {
                Button { context.perform(actions.primary, item) } label: { row.foregroundStyle(.primary) }
            }
        }
        .contextMenu {
            if !isSelecting {
                LibraryItemMenuView(actions: actions, store: context.store) { context.perform($0, item) }
            }
        } preview: {
            if !isSelecting {
                LibraryItemPreviewView(item: item, store: context.store, details: context.details(of: item),
                                       name: context.labels.names[item.id])
            }
        }
        .swipeActions(edge: .trailing) {
            Button("Get Info", systemImage: "info.circle") { context.perform(.getInfo, item) }
                .tint(tintColor)
        }
    }
}
