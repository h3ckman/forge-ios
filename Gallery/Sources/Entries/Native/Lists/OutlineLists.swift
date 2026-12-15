// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension ListsAndRowsEntries {
    static let outlineLists = GalleryEntry(
        id: "native.outline-lists", name: "Outline lists",
        summary: "A tree of folders in one list, each level opening in place.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("list", "List with Children"), Variant("sidebar", "Sidebar Sections"), Variant("selection", "With Selection")],
        states: [.full, .empty, .loading, .error],
        controls: [.textLength],
        rules: [3, 10, 22, 36],
        builtFrom: ["List(_:children:rowContent:)", "List(_:children:selection:rowContent:)", "OutlineGroup", ".listStyle(.sidebar)"],
        usedIn: ["Projects (iPad sidebar)", "Move to folder"],
        whenToUse: "A projects folder as a tree, where folders open in place and a file is one tap away: the iPad sidebar, or picking a folder to move a model to.",
        whenNotToUse: "Not deeper than three levels; push a page instead. Not on iPhone's main lists, where each folder should be its own page.",
        motion: "A folder's chevron turns and its children slide down under it. With Reduce Motion they fade.",
        snippet: """
        List(folders, children: \\.children, selection: $selected) { folder in
            Label(folder.name, systemImage: folder.systemImage)
        }
        """,
        stage: .screen
    ) { context in
        OutlineListsStage(context: context)
    }
}

private struct OutlineListsStage: View {
    let context: EntryContext
    @State private var selected: String? = "Benchy"

    var body: some View {
        let folders = context.listsRowCount(1) == 0 ? [] : ListSamples.folders
        NavigationStack {
            Group {
                switch context.variant {
                case "sidebar": sidebar(folders)
                case "selection": selectable(folders)
                default: plain(folders)
                }
            }
            .listsContentState(context, isEmpty: folders.isEmpty)
            .navigationTitle(context.text("Projects"))
            .accessibilityIdentifier(context.id("tree"))
        }
    }

    private func row(_ folder: ListFolder) -> some View {
        Label(context.text(folder.name), systemImage: folder.systemImage)
            .accessibilityIdentifier(context.id("folder.\(folder.id)"))
    }

    private func plain(_ folders: [ListFolder]) -> some View {
        List(folders, children: \.children) { row($0) }
            .listStyle(.insetGrouped)
    }

    private func sidebar(_ folders: [ListFolder]) -> some View {
        List {
            if !folders.isEmpty {
                Section(context.text("iCloud Drive")) {
                    OutlineGroup(folders.filter { $0.children != nil }, children: \.children) { row($0) }
                }
                Section(context.text("Unsorted")) {
                    ForEach(folders.filter { $0.children == nil }) { row($0) }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func selectable(_ folders: [ListFolder]) -> some View {
        List(folders, children: \.children, selection: $selected) { row($0) }
            .listStyle(.insetGrouped)
            .safeAreaInset(edge: .bottom) {
                if let selected, !folders.isEmpty {
                    Text(context.text("Selected: \(selected)"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(Tokens.Spacing.s)
                        .accessibilityIdentifier(context.id("selected"))
                }
            }
    }
}
