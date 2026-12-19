// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FlowPatternEntries {
    static let nestedMenus = GalleryEntry(
        id: "kit.nested-menus", name: "Nested Menus",
        summary: "Sort and filter menus, pickers inside menus, a primary action, the title menu, and a context menu with a preview.",
        group: .menusAndPickers, layer: .pattern, status: .needsReview,
        variants: [
            Variant("sort-filter", "Sort and Filter", note: "Filter's button names what's on; the list re-sorts as you choose."),
            Variant("pickers", "Pickers Inside"),
            Variant("primary", "Primary Action", note: "Tap Print to print on the usual printer; touch and hold for the others."),
            Variant("title", "Title Menu", note: "Tap the printer's name to switch printers."),
            Variant("context", "Context Menu", note: "Touch and hold a model for its preview and actions."),
        ],
        states: [.full, .empty],
        controls: [.textLength, .toggle("filtered", "Start filtered")],
        rules: [9, 19, 20, 21, 22, 36, 42, 43],
        builtFrom: ["Menu", "SortPicker", "FilterMenuLabel", "Picker in a Menu", ".pickerStyle(.menu)", ".pickerStyle(.inline)",
                    ".pickerStyle(.palette)", "ControlGroup", "Menu(primaryAction:)", ".toolbarTitleMenu", ".navigationSubtitle",
                    ".contextMenu(menuItems:preview:)", ".buttonStyle(.card)", ".pinnedMark(_:)", "FilteredEmptyState",
                    "Button(role: .destructive)"],
        usedIn: ["Library (sort and filter)", "Printer (switch printer)", "Model page (Print)", "Discover (model tiles)"],
        whenToUse: """
            Choices that belong to one button. A View menu holds the sort as a submenu that shows its value, with \
            the order in the field's own words; Filter's button turns into what's on, so a shorter list is never a \
            mystery. Pickers sit inline for a few checkmarks, as a submenu for a longer list, as a palette for a row \
            of symbols. A toolbar button with one usual action takes it as its primary action and keeps the rest \
            for a long press. The title menu switches between peers, such as printers; a context menu offers a \
            thing's actions over a larger preview.
            """,
        whenNotToUse: """
            Filters people change on every visit (chips on the page, the horizontal menu), choices that need \
            explaining (a pushed list with a footer, rule 20), or anything destructive without a confirmation \
            (rule 21). Never more than one level of submenu.
            """,
        motion: """
            Menus grow from their button and shrink back into it without dimming the page; submenus slide in over \
            their parent. The context menu lifts its item and dims the rest. Filter's label cross-fades to what's \
            on. With Reduce Motion menus fade.
            """,
        snippet: """
            Menu {
                SortPicker(Text("Sort By"), field: $sort, ascending: $ascending) {
                    Label("Date Added", systemImage: "calendar").tag(Sort.added)
                        .sortOrderTitles(ascending: Text("Oldest First"), descending: Text("Newest First"))
                    …
                }
                Picker("Show As", selection: $layout) { … }.pickerStyle(.inline)
            } label: { Label("View", systemImage: "ellipsis") }
            Menu { ForEach(materials) { Toggle($0, isOn: …) } } label: {
                FilterMenuLabel(title: Text("Filter"), summary: filters.isEmpty ? nil : Text(summary), count: filters.count)
            }
            """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        NestedMenuStage(context: context)
            .id("\(context.variant).\(context.state.rawValue).\(context.flag("filtered"))")
    }
}

private enum SortField: String, Hashable, Sendable { case name, added, time, weight }
private enum ShowAs: String, Hashable, Sendable { case list, grid }

private struct NestedMenuStage: View {
    let context: EntryContext
    @State private var sort: SortField = .added
    @State private var ascending = false
    @State private var layout: ShowAs = .list
    @State private var materials: Set<String>
    @State private var printer = Samples.printers[0].id
    @State private var printed: String?
    @State private var pinned: Set<String> = []
    @State private var color = "orange"
    @State private var units = "mm"
    @Environment(\.dynamicTypeSize) private var typeSize

    init(context: EntryContext) {
        self.context = context
        _materials = State(initialValue: context.state == .empty ? ["ASA"] : context.flag("filtered") ? ["PETG"] : [])
    }

    private var models: [Samples.Model] {
        let filtered = context.models.filter { materials.isEmpty || materials.contains($0.material) }
        let sorted = filtered.sorted { a, b in
            switch sort {
            case .name: a.name < b.name
            case .added: a.added < b.added
            case .time: a.minutes < b.minutes
            case .weight: a.grams < b.grams
            }
        }
        return ascending ? sorted : sorted.reversed()
    }

    private var currentPrinter: Samples.Printer { Samples.printers.first { $0.id == printer } ?? Samples.printers[0] }

    /// The printers the title menu switches between: none yet when the page is empty.
    private var printers: [Samples.Printer] { context.state == .empty ? [] : Array(context.printers.prefix(6)) }

    /// The tiles the context menu variant shows: none yet when the library is empty.
    private var tileModels: [Samples.Model] { context.state == .empty ? [] : context.models }

    var body: some View {
        NavigationStack {
            page
                .navigationTitle(title)
                .navigationSubtitle(subtitle)
                .toolbar { toolbar }
                .toolbarTitleMenu { if context.variant == "title" { titleMenu } }
        }
    }

    private var title: String {
        guard context.variant == "title" else { return context.text("Library") }
        return printers.isEmpty ? context.text("Printer") : context.text(currentPrinter.name)
    }

    private var subtitle: String {
        switch context.variant {
        case "title":
            if printers.isEmpty { return context.text("No printers yet") }
            if let job = currentPrinter.job, currentPrinter.state == .printing {
                return context.text("Printing \(job) · \(Int(currentPrinter.progress * 100))%")
            }
            return context.text(currentPrinter.state.rawValue.capitalized)
        case "context":
            return context.text("\(tileModels.count) models")
        default:
            return context.text("\(models.count) models")
        }
    }

    @ViewBuilder private var page: some View {
        switch context.variant {
        case "context": tiles
        case "title": printerPage
        default:
            if models.isEmpty {
                FilteredEmptyState(title: Text(context.text("No Models Match")),
                                   filters: materials.sorted().map { Text(context.text($0)) },
                                   clearTitle: Text(context.text("Clear Filters"))) { materials.removeAll() }
            } else {
                List {
                    if let printed { Section { Label(printed, systemImage: "printer.fill") } }
                    ForEach(models) { model in
                        KitEntries.ModelRow(model: model, context: context)
                    }
                }
                .paced(.forge(), value: models.map(\.id))
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        switch context.variant {
        case "sort-filter":
            ToolbarItem(placement: .primaryAction) { filterMenu }
            ToolbarItem(placement: .primaryAction) { viewMenu }
        case "pickers":
            ToolbarItem(placement: .primaryAction) { pickersMenu }
        case "primary":
            ToolbarItem(placement: .primaryAction) { printMenu }
        default:
            ToolbarItem(placement: .primaryAction) { Button(context.text("Add"), systemImage: "plus") {} }
        }
    }

    private var filterSummary: String {
        materials.sorted().map { context.text($0) }.joined(separator: " · ")
    }

    private var filterMenu: some View {
        Menu {
            Section(context.text("Material")) {
                ForEach(["PLA", "PETG", "TPU", "ASA", "PLA Silk"], id: \.self) { material in
                    Toggle(context.text(material), isOn: Binding {
                        materials.contains(material)
                    } set: { on in
                        if on { materials.insert(material) } else { materials.remove(material) }
                    })
                }
            }
            if !materials.isEmpty {
                Button(context.text("Clear Filters"), systemImage: "xmark.circle", role: .destructive) { materials.removeAll() }
            }
        } label: {
            FilterMenuLabel(title: Text(context.text("Filter")), summary: materials.isEmpty ? nil : Text(filterSummary),
                            count: materials.count)
        }
        .menuActionDismissBehavior(.disabled)
        .accessibilityIdentifier(context.id("filter"))
    }

    private func sortField(_ field: SortField, _ title: String, systemImage: String,
                           ascending: String, descending: String) -> some View {
        Label { Text(context.text(title)) } icon: { Image(systemName: systemImage) }
            .tag(field)
            .sortOrderTitles(ascending: Text(context.text(ascending)), descending: Text(context.text(descending)))
    }

    private var viewMenu: some View {
        Menu {
            SortPicker(Text(context.text("Sort By")), field: $sort, ascending: $ascending) {
                sortField(.added, "Date Added", systemImage: "calendar", ascending: "Oldest First", descending: "Newest First")
                sortField(.name, "Name", systemImage: "textformat", ascending: "A to Z", descending: "Z to A")
                sortField(.time, "Print Time", systemImage: "clock", ascending: "Shortest First", descending: "Longest First")
                sortField(.weight, "Weight", systemImage: "scalemass", ascending: "Lightest First", descending: "Heaviest First")
            }
            Picker(selection: $layout) {
                Label(context.text("List"), systemImage: "list.bullet").tag(ShowAs.list)
                Label(context.text("Grid"), systemImage: "square.grid.2x2").tag(ShowAs.grid)
            } label: {
                Text(context.text("Show As"))
            }
            .pickerStyle(.inline)
        } label: {
            Label(context.text("View"), systemImage: "ellipsis")
        }
        .accessibilityIdentifier(context.id("view"))
    }

    private var pickersMenu: some View {
        Menu {
            // A palette: a row of symbols at the top of the menu.
            Picker(context.text("Color"), selection: $color) {
                ForEach([("orange", Color.orange), ("blue", .blue), ("green", .green), ("purple", .purple)], id: \.0) { name, tint in
                    Label(context.text(name.capitalized), systemImage: "circle.fill").tint(tint).tag(name)
                }
            }
            .pickerStyle(.palette)
            ControlGroup {
                Button(context.text("Rotate"), systemImage: "rotate.right") {}
                Button(context.text("Mirror"), systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") {}
                Button(context.text("Center"), systemImage: "dot.scope") {}
            }
            // Inline: checkmarks right in the menu.
            Picker(context.text("Units"), selection: $units) {
                Text(context.text("Millimeters")).tag("mm")
                Text(context.text("Inches")).tag("in")
            }
            .pickerStyle(.inline)
            // A submenu that shows its value.
            Picker(selection: $sort) {
                Text(context.text("Date Added")).tag(SortField.added)
                Text(context.text("Name")).tag(SortField.name)
                Text(context.text("Print Time")).tag(SortField.time)
            } label: {
                Label(context.text("Sort By"), systemImage: "arrow.up.arrow.down")
            }
            .pickerStyle(.menu)
            Menu {
                Button(context.text("Duplicate"), systemImage: "plus.square.on.square") {}
                Button(context.text("Move to Folder…"), systemImage: "folder") {}
            } label: {
                Label(context.text("More"), systemImage: "ellipsis.circle")
            }
            Divider()
            Button(context.text("Delete"), systemImage: "trash", role: .destructive) {}
        } label: {
            Label(context.text("Edit"), systemImage: "slider.horizontal.3")
        }
        .accessibilityIdentifier(context.id("pickers"))
    }

    private var printMenu: some View {
        Menu {
            ForEach(Samples.printers.filter { $0.id != Samples.printers[0].id }) { printer in
                Button {
                    printed = context.text("Sent to \(printer.name)")
                } label: {
                    Label(context.text("Print on \(printer.name)"), systemImage: printer.systemImage)
                    Text(context.text(printer.state.rawValue.capitalized))
                }
                .disabled(printer.state == .offline)
            }
            Divider()
            Button(context.text("Export G-code…"), systemImage: "square.and.arrow.up") {}
        } label: {
            Label(context.text("Print"), systemImage: "printer")
        } primaryAction: {
            printed = context.text("Sent to \(Samples.printers[0].name)")
        }
        .accessibilityIdentifier(context.id("print"))
    }

    @ViewBuilder private var titleMenu: some View {
        Picker(selection: $printer) {
            ForEach(printers) { printer in
                Label {
                    Text(context.text(printer.name))
                    Text(context.text(printer.state.rawValue.capitalized))
                } icon: {
                    Image(systemName: printer.systemImage)
                }
                .tag(printer.id)
            }
        } label: {
            Text(context.text("Printer"))
        }
        .pickerStyle(.inline)
        Divider()
        Button(context.text("Add Printer…"), systemImage: "plus") {}
    }

    @ViewBuilder private var printerPage: some View {
        if printers.isEmpty {
            ContentUnavailableView {
                Label(context.text("No Printers"), systemImage: "printer")
            } description: {
                Text(context.text("Add a printer to see its temperatures here and switch between printers from the title."))
            } actions: {
                Button(context.text("Add Printer")) {}
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("add-printer"))
            }
        } else {
            printerDetails
        }
    }

    private var printerDetails: some View {
        List {
            Section {
                HStack(spacing: Tokens.Spacing.m) {
                    IconTile(systemImage: currentPrinter.systemImage, color: currentPrinter.color, size: .large)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(currentPrinter.model)).font(.headline)
                        Text(context.text(currentPrinter.connector)).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            Section(context.text("Temperatures")) {
                LabeledContent(context.text("Nozzle"), value: context.temperature(Double(currentPrinter.nozzle)))
                LabeledContent(context.text("Bed"), value: context.temperature(Double(currentPrinter.bed)))
            }
        }
        .paced(.forge(), value: printer)
    }

    @ViewBuilder private var tiles: some View {
        if tileModels.isEmpty {
            ContentUnavailableView {
                Label(context.text("No Models"), systemImage: "cube")
            } description: {
                Text(context.text("Models you import show up here; touch and hold one for its actions."))
            } actions: {
                Button(context.text("Import a Model")) {}
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("import"))
            }
        } else {
            tileGrid
        }
    }

    private var tileGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth(for: typeSize)), spacing: Tokens.Spacing.m)],
                      spacing: Tokens.Spacing.m) {
                ForEach(tileModels) { model in
                    tile(model)
                        .contextMenu {
                            Button(context.text("Open on the Plate"), systemImage: "cube") {}
                            Button(context.text(pinned.contains(model.id) ? "Unpin" : "Pin"),
                                   systemImage: pinned.contains(model.id) ? "pin.slash" : "pin") {
                                if pinned.contains(model.id) { pinned.remove(model.id) } else { pinned.insert(model.id) }
                            }
                            Menu {
                                ForEach(Samples.printers.prefix(3)) { printer in
                                    Button(context.text(printer.name), systemImage: printer.systemImage) {}
                                }
                            } label: {
                                Label(context.text("Print On"), systemImage: "printer")
                            }
                            ShareLink(item: model.name)
                            Divider()
                            Button(context.text("Delete"), systemImage: "trash", role: .destructive) {}
                        } preview: {
                            ModelPreview(model: model, context: context)
                        }
                        .accessibilityIdentifier(context.id("tile.\(model.id)"))
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .background(Backdrop.groupedBackground)
    }

    private func tile(_ model: Samples.Model) -> some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                KitEntries.ModelArt(model: model)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                Text(context.text(model.name)).font(.headline).lineLimit(2)
                Text(verbatim: "\(model.material) · \(model.minutes) min").font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(Tokens.Spacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.card)
        .pinnedMark(pinned.contains(model.id))
        .contentShape(.contextMenuPreview, .rect(cornerRadius: Tokens.Radius.xl))
    }
}

/// The larger preview a context menu lifts: the art, the name and what it takes to print.
private struct ModelPreview: View {
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            KitEntries.ModelArt(model: model)
                .frame(height: Tokens.Size.thumbnail * 4)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(context.text(model.name)).font(.title3.bold())
                Text(verbatim: "\(model.author) · \(model.license)").font(.subheadline).foregroundStyle(.secondary)
                Text(verbatim: "\(model.material) · \(model.grams) g · \(model.minutes) min").font(.subheadline)
            }
            .padding([.horizontal, .bottom], Tokens.Spacing.l)
        }
        .frame(width: Tokens.Size.inspectorWidth)
    }
}
