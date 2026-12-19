// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Library as icons: an adaptive grid of cards in sections (Folders, then Files), the page's
/// header (Continue, chips) above and its footer below. A folder or a project is a link that
/// zooms into its page; a file is a button that looks at it. In select mode a tap selects.
///
/// App-side until ForgeUI has it (kit gap): `CollectionBrowser` has no sections, one route
/// type that it always pushes, and no per-item activation.
struct LibraryGridView<Header: View, Footer: View>: View {
    let sections: [LibraryBrowserSection]
    let context: LibraryItemContext
    let isSelecting: Bool
    @Binding var selection: Set<URL>
    let zoom: Namespace.ID
    @ViewBuilder let header: Header
    @ViewBuilder let footer: Footer
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                header
                ForEach(sections) { section in
                    Section {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth(for: typeSize)),
                                                     spacing: Tokens.Spacing.m, alignment: .top)],
                                  spacing: Tokens.Spacing.m) {
                            ForEach(section.items) { cell($0) }
                        }
                    } header: {
                        if let title = section.title {
                            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                        }
                    }
                }
                footer
            }
        }
        .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
        .contentMargins(.vertical, Tokens.Spacing.s, for: .scrollContent)
        .cardSize(.regular)
        .accessibilityIdentifier("library.grid")
    }

    private func cell(_ item: LibraryItem) -> some View {
        let actions = context.actions(for: item)
        let card = LibraryCardView(item: item, store: context.store, details: context.details(of: item),
                                   name: context.labels.names[item.id], detail: context.labels.details[item.id],
                                   isOpening: context.opening == item.id)
        return Group {
            if isSelecting {
                Button { toggle(item) } label: { card }
            } else if case .page(let page) = actions.primary {
                NavigationLink(value: page) { card }
            } else {
                Button { context.perform(actions.primary, item) } label: { card }
            }
        }
        .buttonStyle(.card)
        .selectionMark(isSelecting: isSelecting, isSelected: selection.contains(item.id))
        .zoomSource(id: item.id, in: zoom)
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
    }

    private func toggle(_ item: LibraryItem) {
        if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
    }
}
