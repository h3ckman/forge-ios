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
            Variant("printer", "On a printer"),
        ],
        states: [.full, .empty, .loading, .error],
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
        stage: .inline(minHeight: 440)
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
    @State private var confirmsDelete = false
    @State private var last: String?
    @State private var selection: Set<String> = []
    @State private var editMode = EditMode.inactive
    /// The tiles' least width grows with the text, so names wrap whole words, not syllables.
    @ScaledMetric(relativeTo: .subheadline) private var tileWidth = 104.0

    init(context: EntryContext) {
        self.context = context
        let count = context.state == .full ? context.itemCount : 0
        _items = State(initialValue: (0..<count).map { index in
            let model = Samples.models[index % Samples.models.count]
            return ContextModel(id: "\(model.id)-\(index)", model: model)
        })
    }

    var body: some View {
        Group {
            if context.variant == "printer" {
                PrinterContextMenus(context: context)
            } else if context.state == .loading {
                if context.variant == "selection" { loadingList } else { loadingGrid }
            } else if context.state == .error {
                ContentUnavailableView {
                    Label(context.text("Can't Read the Folder"), systemImage: "exclamationmark.icloud")
                } description: {
                    Text(context.text("iCloud Drive didn't answer. Your models are safe; try again in a moment."))
                } actions: {
                    Button(context.text("Try Again")) {}
                        .buttonStyle(.borderedProminent).tint(.accentFill)
                        .accessibilityIdentifier(context.id("retry"))
                }
            } else if items.isEmpty {
                ContentUnavailableView {
                    Label(context.text("No Models"), systemImage: "cube")
                } description: {
                    Text(context.text("Models you import show up here."))
                } actions: {
                    Button(context.text("Import a Model")) {}
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier(context.id("import"))
                }
            } else if context.variant == "selection" {
                selectionList
            } else {
                grid
            }
        }
        .confirmationDialog(deleteTitle, isPresented: $confirmsDelete, titleVisibility: .visible,
                            presenting: pendingDelete) { models in
            Button(context.text("Delete"), role: .destructive) {
                let ids = Set(models.map(\.id))
                items.removeAll { ids.contains($0.id) }
                selection.subtract(ids)
            }
            Button(context.text("Cancel"), role: .cancel) {}
        } message: { _ in
            Text(context.text("The files stay in their folder; Thingforge forgets them."))
        }
    }

    private func confirmDelete(_ models: [ContextModel]) {
        pendingDelete = models
        confirmsDelete = true
    }

    private var deleteTitle: String {
        pendingDelete.count == 1
            ? context.text("Delete \(pendingDelete[0].model.name)?")
            : context.text("Delete \(pendingDelete.count) models?")
    }

    // MARK: Model tiles

    /// While the folder is read: the grid's layout with placeholder tiles, and no menus yet.
    private var loadingGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: Tokens.Spacing.m, alignment: .top)],
                  spacing: Tokens.Spacing.m) {
            ForEach(Samples.models.prefix(3)) { model in
                ContextModelTile(model: model, context: context)
            }
        }
        .redacted(reason: .placeholder)
        .frame(maxWidth: 460)
        .accessibilityLabel(Text(context.text("Loading models")))
    }

    private var grid: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: Tokens.Spacing.m, alignment: .top)],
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
            Button(context.text("Delete Model"), systemImage: "trash", role: .destructive) { confirmDelete([item]) }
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
                    modelRow(item.model)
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
                        Button(context.text("Delete Model"), systemImage: "trash", role: .destructive) { confirmDelete(picked) }
                    }
                } else {
                    Button(context.text("Open \(picked.count) on the Plate"), systemImage: "square.stack.3d.up") { open(picked) }
                    Button(context.text("Move \(picked.count) to a Group"), systemImage: "folder") {
                        last = context.text("Move to a Group")
                    }
                    Section {
                        Button(context.text("Delete \(picked.count) Models"), systemImage: "trash", role: .destructive) {
                            confirmDelete(picked)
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

    /// While the folder is read: the list's layout with placeholder rows, and no menus yet.
    private var loadingList: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack {
                Text(context.text("Reading the folder…"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(context.text("Select")) {}
                    .disabled(true)
            }
            List {
                ForEach(Samples.models.prefix(3)) { model in
                    modelRow(model)
                }
            }
            .redacted(reason: .placeholder)
            .formsStageHeight(300)
            .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            .accessibilityLabel(Text(context.text("Loading models")))
        }
    }

    private func modelRow(_ model: Samples.Model) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: model.systemImage, color: model.color, size: .small)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name))
                Text("\(model.material) · \(model.minutes) min")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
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

/// The context menu's preview: the model larger, with its source and license (D-33).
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

/// Printers with their own context menu: the preview shows the live state, the menu what the
/// printer can do now (rule 19: unavailable items stay, dimmed).
private struct PrinterContextMenus: View {
    let context: EntryContext
    @State private var last: String?
    @State private var confirming: Samples.Printer?
    @State private var confirmsCancel = false

    private var printers: [Samples.Printer] {
        switch context.state {
        case .empty: []
        default: Array(Samples.printers.prefix(4))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if printers.isEmpty {
                ContentUnavailableView {
                    Label(context.text("No Printers"), systemImage: "printer")
                } description: {
                    Text(context.text("Add a Moonraker or OctoPrint printer, or export files only."))
                } actions: {
                    Button(context.text("Add Printer")) {}
                        .buttonStyle(.borderedProminent).tint(.accentFill)
                }
            } else {
                List {
                    if context.state == .error {
                        Section {
                            Label(context.text("\(Samples.printers[0].name) didn't answer"), systemImage: "wifi.slash")
                            Button(context.text("Retry"), systemImage: "arrow.clockwise") { last = context.text("Retry") }
                                .accessibilityIdentifier(context.id("retry"))
                        } footer: {
                            Text(context.text("Check that it's on and on the same network. The other printers are fine."))
                        }
                    }
                    Section {
                        ForEach(printers) { printer in
                            row(printer)
                                .contextMenu {
                                    menu(printer)
                                } preview: {
                                    preview(printer)
                                }
                                .accessibilityIdentifier(context.id("printer-\(printer.id)"))
                        }
                        .redacted(reason: context.state == .loading ? .placeholder : [])
                    } footer: {
                        Text(last.map { context.text("Chose \($0)") } ?? context.text("Touch and hold a printer."))
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .formsStageHeight(context.state == .error ? 580 : 420)
            }
        }
        .frame(maxWidth: 460)
        .confirmationDialog(context.text("Cancel the print?"), isPresented: $confirmsCancel, titleVisibility: .visible,
                            presenting: confirming) { _ in
            Button(context.text("Cancel Print"), role: .destructive) { last = context.text("Cancel Print") }
            Button(context.text("Keep Printing"), role: .cancel) {}
        } message: { _ in
            Text(context.text("A canceled print can't be resumed."))
        }
    }

    private func state(_ printer: Samples.Printer) -> Samples.Printer.State {
        context.state == .error && printer.id == Samples.printers[0].id ? .offline : printer.state
    }

    private func row(_ printer: Samples.Printer) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(printer.name))
                Label(context.text(GlanceStatus.word(state(printer), printer: printer)),
                      systemImage: GlanceStatus.symbol(state(printer)))
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline)
                    .foregroundStyle(Color(GlanceStatus.color(state(printer))))
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    @ViewBuilder private func menu(_ printer: Samples.Printer) -> some View {
        let state = state(printer)
        let busy = state == .printing || state == .paused
        Button(context.text("Open"), systemImage: "arrow.up.forward.square") { last = context.text("Open \(printer.name)") }
        Section {
            if state == .paused {
                Button(context.text("Resume"), systemImage: "play") { last = context.text("Resume") }
            } else {
                Button(context.text("Pause"), systemImage: "pause") { last = context.text("Pause") }
                    .disabled(state != .printing)
            }
            Button(context.text("Camera"), systemImage: "video") { last = context.text("Camera") }
                .disabled(state == .offline)
            Menu(context.text("Preheat"), systemImage: "flame") {
                ForEach(Samples.filaments.prefix(3)) { filament in
                    Button("\(filament.material) · \(filament.nozzle) °C") { last = context.text("Preheat for \(filament.material)") }
                }
            }
            .disabled(busy || state == .offline)
        }
        if state == .offline {
            Button(context.text("Reconnect"), systemImage: "arrow.clockwise") { last = context.text("Reconnect") }
        }
        if busy {
            Section {
                Button(context.text("Cancel Print"), systemImage: "xmark.octagon", role: .destructive) {
                    confirming = printer
                    confirmsCancel = true
                }
            }
        }
    }

    private func preview(_ printer: Samples.Printer) -> some View {
        let state = state(printer)
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            GlassHeroArt(systemImage: printer.job == nil ? printer.systemImage : "building.columns.fill", backdrop: .darkPhoto)
                .frame(minWidth: 280)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(printer.name)).font(.headline)
                Text("\(printer.model) · \(printer.connector)").font(.subheadline).foregroundStyle(.secondary)
                if state != .offline {
                    Text(context.text("Nozzle \(printer.nozzle) °C · Bed \(printer.bed) °C"))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if let job = printer.job, state == .printing || state == .paused {
                    ProgressView(value: printer.progress) {
                        Text(context.text(job)).font(.subheadline)
                    }
                }
            }
        }
        .padding(Tokens.Spacing.l)
    }
}
