// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let contextMenus = GalleryEntry(
        id: "native.context-menus", name: "Context menus",
        summary: "An item's commands on touch and hold, with a larger preview of it.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("preview", "With a preview"),
            Variant("lift", "Without a preview"),
            Variant("selection", "On a list selection"),
        ],
        states: [.full, .empty],
        controls: [.textLength, .items],
        rules: [19, 21, 43],
        builtFrom: [".contextMenu { } preview: { }", ".contextMenu(menuItems:)",
                    ".contextMenu(forSelectionType:menu:primaryAction:)", "List(selection:)",
                    "Button(role: .destructive)", ".confirmationDialog"],
        usedIn: ["Projects (models)", "Printer (history)", "Discover (results)"],
        whenToUse: """
            The commands for one thing (a model, a print, a printer) where it appears, on touch and hold. A \
            preview shows the item larger with its details, so people know what they're acting on. In a list \
            with selection, one menu serves one item, several, or the empty space, and a tap opens. Every \
            command is also reachable another way: a button, a swipe or the detail page.
            """,
        whenNotToUse: """
            The only way to reach a command (people don't find touch and hold), the page's main action, or \
            confirming a destructive action, which takes a confirmation dialog after the menu.
            """,
        motion: """
            The item lifts and grows a little, the page blurs and dims behind it, and the menu grows beside it; \
            with a preview, the item morphs into the preview. Letting go over an item chooses it. With Reduce \
            Motion the lift and scale are skipped and the menu fades in.
            """,
        snippet: """
            ModelTile(model)
                .contextMenu {
                    Button("Open on the Plate", systemImage: "square.stack.3d.up") { … }
                    Section { Button("Delete Model", systemImage: "trash", role: .destructive) { … } }
                } preview: {
                    ModelPreview(model)
                }
            """,
        stage: .inline(minHeight: 300)
    ) { context in
        ContextMenusStage(context: context)
            .id("\(context.variant).\(context.state.rawValue).\(context.itemCount)")
    }
}

private struct ContextModel: Identifiable, Hashable {
    let id: String
    let model: Samples.Model
}

private struct ContextMenusStage: View {
    let context: EntryContext
    @State private var items: [ContextModel]
    @State private var pendingDelete: [ContextModel] = []
    @State private var last: String?
    @State private var selection: Set<String> = []
    @State private var editMode = EditMode.inactive

    init(context: EntryContext) {
        self.context = context
        let count = context.state == .empty ? 0 : context.itemCount
        _items = State(initialValue: (0..<count).map { index in
            let model = Samples.models[index % Samples.models.count]
            return ContextModel(id: "\(model.id)-\(index)", model: model)
        })
    }

    var body: some View {
        Group {
            if items.isEmpty {
                ContentUnavailableView {
                    Label(context.text("No Models"), systemImage: "cube")
                } description: {
                    Text(context.text("Models you import show up here."))
                }
            } else if context.variant == "selection" {
                selectionList
            } else {
                grid
            }
        }
        .confirmationDialog(deleteTitle, isPresented: Binding(get: { !pendingDelete.isEmpty },
                                                              set: { if !$0 { pendingDelete = [] } }),
                            titleVisibility: .visible) {
            Button(context.text("Delete"), role: .destructive) {
                let ids = Set(pendingDelete.map(\.id))
                items.removeAll { ids.contains($0.id) }
                selection.subtract(ids)
                pendingDelete = []
            }
            Button(context.text("Cancel"), role: .cancel) {}
        } message: {
            Text(context.text("The files stay in their folder; Thingforge forgets them."))
        }
    }

    private var deleteTitle: String {
        pendingDelete.count == 1
            ? context.text("Delete \(pendingDelete[0].model.name)?")
            : context.text("Delete \(pendingDelete.count) models?")
    }

    // MARK: Model tiles

    private var grid: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: Tokens.Spacing.m, alignment: .top)],
                      spacing: Tokens.Spacing.m) {
                ForEach(items.prefix(6)) { item in
                    tile(item)
                }
            }
            Text(last.map { context.text("Chose \($0)") } ?? context.text("Touch and hold a model."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 460)
    }

    @ViewBuilder private func tile(_ item: ContextModel) -> some View {
        let tile = ContextModelTile(model: item.model, context: context)
            .accessibilityIdentifier(context.id("tile-\(item.id)"))
        if context.variant == "lift" {
            tile.contextMenu { menu(for: item) }
        } else {
            tile.contextMenu {
                menu(for: item)
            } preview: {
                ContextModelPreview(model: item.model, context: context)
            }
        }
    }

    @ViewBuilder private func menu(for item: ContextModel) -> some View {
        Button(context.text("Open on the Plate"), systemImage: "square.stack.3d.up") { last = context.text("Open on the Plate") }
        Button(context.text("Rename"), systemImage: "pencil") { last = context.text("Rename") }
        Button(context.text("Share"), systemImage: "square.and.arrow.up") { last = context.text("Share") }
        Section {
            Button {} label: {
                Label {
                    Text(context.text("Print Again"))
                    Text(context.text("Not printed yet"))
                } icon: {
                    Image(systemName: "printer")
                }
            }
            .disabled(true)
        }
        Section {
            Button(context.text("Delete Model"), systemImage: "trash", role: .destructive) { pendingDelete = [item] }
        }
    }

    // MARK: A list with selection

    private var selectionList: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack {
                Text(selectionSummary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(editMode.isEditing ? context.text("Done") : context.text("Select")) {
                    withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    if !editMode.isEditing { selection = [] }
                }
                .accessibilityIdentifier(context.id("select"))
            }
            List(selection: $selection) {
                ForEach(items) { item in
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: item.model.systemImage, color: item.model.color, size: .small)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(item.model.name))
                            Text("\(item.model.material) · \(item.model.minutes) min")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .contextMenu(forSelectionType: String.self) { ids in
                let picked = items.filter { ids.contains($0.id) }
                if picked.isEmpty {
                    Button(context.text("New Group"), systemImage: "folder.badge.plus") { last = context.text("New Group") }
                } else if picked.count == 1 {
                    Button(context.text("Open"), systemImage: "arrow.up.forward.square") { open(picked) }
                    Button(context.text("Rename"), systemImage: "pencil") { last = context.text("Rename") }
                    Section {
                        Button(context.text("Delete Model"), systemImage: "trash", role: .destructive) { pendingDelete = picked }
                    }
                } else {
                    Button(context.text("Open \(picked.count) on the Plate"), systemImage: "square.stack.3d.up") { open(picked) }
                    Button(context.text("Move \(picked.count) to a Group"), systemImage: "folder") {
                        last = context.text("Move to a Group")
                    }
                    Section {
                        Button(context.text("Delete \(picked.count) Models"), systemImage: "trash", role: .destructive) {
                            pendingDelete = picked
                        }
                    }
                }
            } primaryAction: { ids in
                open(items.filter { ids.contains($0.id) })
            }
            .environment(\.editMode, $editMode)
            .formsStageHeight(300)
            .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            .accessibilityIdentifier(context.id("list"))
        }
    }

    private var selectionSummary: String {
        if let last { return context.text("Chose \(last)") }
        return selection.isEmpty
            ? context.text("Tap to open; touch and hold for more.")
            : context.text("\(selection.count) selected")
    }

    private func open(_ picked: [ContextModel]) {
        guard !picked.isEmpty else { return }
        last = picked.count == 1 ? context.text("Open \(picked[0].model.name)") : context.text("Open \(picked.count) models")
    }
}

/// A model in the library grid: its art, name, and what it takes to print.
private struct ContextModelTile: View {
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Rectangle().fill(model.color.gradient)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Image(systemName: model.systemImage)
                        .font(.largeTitle)
                        .foregroundStyle(.white)
                }
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            Text(context.text(model.name))
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
            Text("\(model.material) · \(model.minutes) min")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .contentShape(.rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

/// The context menu's preview: the model larger, with its source and licence (D-33).
private struct ContextModelPreview: View {
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            Rectangle().fill(model.color.gradient)
                .frame(minWidth: 280, minHeight: 200)
                .overlay {
                    Image(systemName: model.systemImage)
                        .font(.system(.largeTitle).weight(.semibold))
                        .imageScale(.large)
                        .foregroundStyle(.white)
                }
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name)).font(.headline)
                Text("\(model.author) · \(model.license)").font(.subheadline).foregroundStyle(.secondary)
                Text("\(model.material) · \(model.grams) g · \(model.minutes) min")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(Tokens.Spacing.l)
    }
}
