// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
/// Labeled content and outline lists are declared beside their stages in `Lists/`.
enum ListsAndRowsEntries {
    static let all: [GalleryEntry] = [
        listStyles, rows, labeledContent, swipeActions, selection, disclosureGroups, outlineLists, sections,
    ]

    static let listStyles = GalleryEntry(
        id: "native.list-styles", name: "List styles", summary: "Rows of things, in the list style that suits the screen.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("plain", "Plain"), Variant("inset-grouped", "Inset Grouped"),
                   Variant("grouped", "Grouped"), Variant("sidebar", "Sidebar"), Variant("editing", "In Edit Mode"),
                   Variant("indexed", "Section Index")],
        states: [.full, .empty, .loading, .error],
        controls: [.items, .textLength],
        rules: [1, 10, 12, 22, 36],
        builtFrom: ["List", "Section", ".listStyle(.plain)", ".listStyle(.insetGrouped)", ".listStyle(.grouped)",
                    ".listStyle(.sidebar)", "EditButton", ".onDelete", ".onMove", ".listSectionIndexVisibility(.visible)",
                    ".sectionIndexLabel(_:)", "ContentUnavailableView", ".redacted(reason: .placeholder)"],
        usedIn: ["Projects", "Printer list", "Settings", "Print history"],
        whenToUse: "Plain for long lists of one kind of thing, such as a projects folder or print history. Inset grouped for settings and short sets of rows in sections. Sidebar for the iPad sidebar's places. A section index on a long list sorted by name.",
        whenNotToUse: "Not for pictures first: models with thumbnails read better in a grid. Grouped (edge to edge) only where a screen already uses it; inset grouped is the default for sections. No section index on a short list or one sorted by date.",
        motion: "Rows slide in and out on the system spring when the data changes; a push slides the next page in. In edit mode the delete circles and reorder handles slide in from the edges. With Reduce Motion they fade.",
        snippet: """
        List(models) { model in
            NavigationLink(model.name, value: model)
        }
        .listStyle(.insetGrouped)
        """,
        stage: .screen
    ) { context in
        ListStylesStage(context: context)
            .id("\(context.variant).\(context.itemCount).\(context.state.rawValue)")
    }

    static let rows = GalleryEntry(
        id: "native.rows", name: "Rows", summary: "Icons, values, badges and the right row end.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("icons", "Icons"), Variant("values", "Values"), Variant("badges", "Badges"), Variant("ends", "Row Ends"),
                   Variant("two-line", "Two-Line Subtitles"), Variant("accessories", "Toggle, Stepper and Menu"),
                   Variant("destructive", "Destructive Rows")],
        states: [.full, .disabled],
        controls: [.showImage, .showBadge, .textLength],
        rules: [10, 21, 25, 36, 42, 43],
        builtFrom: ["Label", "LabeledContent", ".badge(_:)", "NavigationLink", "Link", "Toggle", "Stepper",
                    "Picker(.menu)", "Menu", "Button(role: .destructive)", ".confirmationDialog", "IconTile"],
        usedIn: ["Settings", "Printer details", "Projects"],
        whenToUse: "A row is one thing or one fact. Give things with an identity (printers, materials, sources) a color tile, actions a flat symbol, facts a trailing value, and counts a badge. A setting can end in its control: a switch, a stepper or a menu.",
        whenNotToUse: "Don't put several buttons or values in one row; split it, or open a page. Don't add a chevron to a row that goes nowhere. Keep destructive rows in their own section at the end, and ask first.",
        motion: "A tapped row highlights and the next page pushes in; returning fades the highlight. A menu grows from its row. With Reduce Motion the push fades.",
        snippet: """
        NavigationLink(value: printer) {
            LabeledContent {
                Text(printer.connector)
            } label: {
                Label { Text(printer.name) } icon: {
                    IconTile(systemImage: "printer.fill", color: .orange, size: .small)
                }
            }
        }
        .badge(queued)
        """,
        stage: .screen
    ) { context in
        RowsStage(context: context)
    }

    static let swipeActions = GalleryEntry(
        id: "native.swipe-actions", name: "Swipe actions", summary: "Quick actions behind a row, for a print queue.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("both", "Leading and Trailing"), Variant("trailing", "Trailing Only"),
                   Variant("pinned", "Pinned Section"), Variant("undo", "Remove with Undo")],
        states: [.full, .empty, .loading, .error],
        controls: [.toggle("full-swipe", "Full swipe", true), .textLength],
        rules: [21, 22, 38, 43],
        builtFrom: [".swipeActions(edge:allowsFullSwipe:content:)", "Button(role: .destructive)", ".contextMenu",
                    ".safeAreaInset(edge: .bottom)", ".glassEffect"],
        usedIn: ["Print queue", "Print history", "Printer list"],
        whenToUse: "For the two or three things people do to a row again and again: print next, pin, remove. Swipes are hidden, so the same actions are in the row's context menu too. A removal that's easy to undo needs no question: offer Undo instead.",
        whenNotToUse: "Not for the only way to do something, and not for actions that need a choice first. Keep a full swipe for an action that's safe or easy to undo.",
        motion: "The row slides with the finger to show the actions; a full swipe stretches the first action across the row and the row collapses. A pinned row moves to the top. The Undo banner rises from the bottom and fades away. Swipes track the finger even with Reduce Motion; the banner fades.",
        snippet: """
        .swipeActions(edge: .trailing) {
            Button("Print Next", systemImage: "arrow.up.to.line") { … }
            Button("Remove", systemImage: "trash", role: .destructive) { … }
        }
        """,
        stage: .screen
    ) { context in
        SwipeStage(context: context)
            .id(context.variant)
    }

    static let selection = GalleryEntry(
        id: "native.selection", name: "Selection and edit mode", summary: "Pick one row, or select many and act on them.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("multi", "Select Mode"), Variant("single", "Single"), Variant("reorder", "Reorder and Delete"),
                   Variant("select-all", "Select All"), Variant("none", "Nothing Selected")],
        states: [.full, .empty, .loading],
        controls: [.textLength],
        rules: [12, 21, 22, 24],
        builtFrom: ["List(selection:)", "EditButton", "EditMode", "ToolbarItemGroup(placement: .bottomBar)", ".onMove", ".onDelete",
                    "ToolbarItem(placement: .topBarLeading)"],
        usedIn: ["Projects", "Print history", "Printer queue"],
        whenToUse: "Select mode for acting on several rows at once (print, share, delete), with Select All at the leading end. Single selection for a list beside its detail on iPad. Reorder where order means something, like a print queue.",
        whenNotToUse: "Not for choosing an option in settings; that's a picker. Don't leave the bottom actions active with nothing selected.",
        motion: "Selection circles slide in from the leading edge and the toolbar swaps in; reorder handles appear on the trailing edge. With Reduce Motion they fade.",
        snippet: """
        List(models, selection: $selection) { model in
            Text(model.name)
        }
        .navigationTitle(isEditing ? "\\(selection.count) Selected" : "Models")
        .toolbar { EditButton() }
        """,
        stage: .screen
    ) { context in
        SelectionStage(context: context)
            .id("\(context.variant).\(context.state.rawValue)")
    }

    static let disclosureGroups = GalleryEntry(
        id: "native.disclosure-groups", name: "Disclosure groups", summary: "Rows that open to show more, or a folder tree.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("outline", "Folder Tree"), Variant("disclosure", "Disclosure Group"),
                   Variant("collapsed", "Collapsed by Default")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [10, 25, 36, 39],
        builtFrom: ["OutlineGroup", "DisclosureGroup(_:isExpanded:content:)", "List"],
        usedIn: ["Projects (folders and groups)", "Printer settings (Advanced)"],
        whenToUse: "A folder tree when projects nest in groups. A disclosure group to tuck away settings most people never change; start it collapsed when the settings above are the ones that matter.",
        whenNotToUse: "Not more than two or three levels deep; past that, push a page. Not to hide something people need on every visit.",
        motion: "The chevron turns and the child rows slide down from their parent. With Reduce Motion they fade in.",
        snippet: """
        List {
            OutlineGroup(folders, children: \\.children) { folder in
                Label(folder.name, systemImage: folder.systemImage)
            }
        }
        """,
        stage: .screen
    ) { context in
        DisclosureStage(context: context)
            .id(context.variant)
    }

    static let sections = GalleryEntry(
        id: "native.sections", name: "Section headers and footers", summary: "Titles over groups of rows, and footers that explain.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("headers", "Headers and Footers"), Variant("collapsible", "Collapsible"),
                   Variant("prominent", "Prominent Headers"), Variant("pinned", "Pinned in a Plain List")],
        states: [.full, .disabled],
        controls: [.toggle("footer", "Show footers", true), .textLength],
        rules: [25, 35, 44],
        builtFrom: ["Section(content:header:footer:)", "Section(isExpanded:content:header:)", ".headerProminence(.increased)",
                    ".listStyle(.plain)", "Toggle"],
        usedIn: ["Settings", "Printer settings", "iPad sidebar", "Print history"],
        whenToUse: "A header names a group of rows; a footer explains what a toggle does or what a setting changes. Collapsible sections in a sidebar, so long groups can fold away. Prominent headers where sections are the page's main parts. A plain list's headers stay pinned while their rows scroll, for history by day.",
        whenNotToUse: "Don't write a header for a single obvious row, or a footer that repeats the label. Don't make settings sections collapsible.",
        motion: "A collapsible section's rows slide up under its header and its chevron turns. A pinned header is pushed off by the next one. With Reduce Motion the folding fades.",
        snippet: """
        Section {
            Toggle("Notify when done", isOn: $notify)
        } header: {
            Text("Notifications")
        } footer: {
            Text("Get a notification when a print finishes.")
        }
        """,
        stage: .screen
    ) { context in
        SectionsStage(context: context)
    }
}

// MARK: - List styles

private struct ListStylesStage: View {
    let context: EntryContext
    @State private var editing: [ListSampleItem]
    @State private var editMode: EditMode = .active

    init(context: EntryContext) {
        self.context = context
        _editing = State(initialValue: ListSamples.items(context.listsRowCount(context.itemCount)))
    }

    var body: some View {
        let items = ListSamples.items(context.listsRowCount(context.itemCount))
        NavigationStack {
            Group {
                switch context.variant {
                case "editing": editingList
                case "indexed": indexed(items)
                default: styled(standard(items))
                }
            }
            .listsContentState(context, isEmpty: context.variant == "editing" ? editing.isEmpty : items.isEmpty)
            .navigationTitle(context.text("Library"))
            .navigationDestination(for: ListSampleItem.self) { ListsModelDetail(item: $0, context: context) }
            .accessibilityIdentifier(context.id("list"))
        }
    }

    private func standard(_ items: [ListSampleItem]) -> some View {
        List {
            Section {
                ForEach(items) { item in
                    NavigationLink(value: item) {
                        ListsModelRow(item: item, context: context, showsTile: context.variant != "sidebar")
                    }
                }
            } header: {
                if !items.isEmpty { Text(context.text("Recent")) }
            }
            if !items.isEmpty {
                Section(context.text("Printers")) {
                    ForEach(Samples.printers.prefix(3)) { printer in
                        LabeledContent {
                            Text(ListSamples.state(printer, context))
                        } label: {
                            Label {
                                Text(context.text(printer.name))
                            } icon: {
                                if context.variant == "sidebar" {
                                    Image(systemName: printer.systemImage)
                                } else {
                                    IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// The list in edit mode: delete circles on the leading edge, handles on the trailing one.
    private var editingList: some View {
        List {
            Section {
                ForEach(editing) { item in
                    ListsModelRow(item: item, context: context)
                }
                .onDelete { editing.remove(atOffsets: $0) }
                .onMove { editing.move(fromOffsets: $0, toOffset: $1) }
            } footer: {
                if !editing.isEmpty {
                    Text(context.text("Drag a handle to reorder, or tap a red circle to remove a model from Recents."))
                }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, $editMode)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
                    .disabled(editing.isEmpty)
                    .accessibilityIdentifier(context.id("edit"))
            }
        }
    }

    /// A long list sorted by name, in sections by first letter, with the index down the side.
    private func indexed(_ items: [ListSampleItem]) -> some View {
        let named = items.map { (item: $0, name: $0.name(context)) }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let letters = Dictionary(grouping: named) { String($0.name.prefix(1)).uppercased() }
        return List {
            ForEach(letters.keys.sorted(), id: \.self) { letter in
                Section(letter) {
                    ForEach(letters[letter] ?? [], id: \.item.id) { entry in
                        NavigationLink(value: entry.item) {
                            ListsModelRow(item: entry.item, context: context)
                        }
                    }
                }
                .sectionIndexLabel(letter)
            }
        }
        .listStyle(.plain)
        .listSectionIndexVisibility(.visible)
    }

    @ViewBuilder private func styled(_ list: some View) -> some View {
        switch context.variant {
        case "inset-grouped": list.listStyle(.insetGrouped)
        case "grouped": list.listStyle(.grouped)
        case "sidebar": list.listStyle(.sidebar)
        default: list.listStyle(.plain)
        }
    }
}

// MARK: - Rows

/// Where a row in the rows stage leads: a page titled with the row's name.
private struct RowRoute: Hashable {
    let title: String
}

private struct RowsStage: View {
    let context: EntryContext
    private static let docs = URL(string: "https://example.com/thingforge/help")!
    @State private var light = true
    @State private var copies = 2
    @State private var material = "PLA"
    @State private var sort = "Name"
    @State private var confirmsRemove = false
    @State private var confirmsForget = false

    var body: some View {
        NavigationStack {
            List {
                switch context.variant {
                case "values": values
                case "badges": badges
                case "ends": ends
                case "two-line": twoLine
                case "accessories": accessories
                case "destructive": destructive
                default: icons
                }
            }
            .listStyle(.insetGrouped)
            .disabled(context.state == .disabled)
            .navigationTitle(context.text("Printer"))
            .navigationDestination(for: RowRoute.self) { route in
                Text(route.title).navigationTitle(route.title)
            }
        }
    }

    private var showsImage: Bool { context.flag(EntryControl.showImage.id) }
    private var showsBadge: Bool { context.flag(EntryControl.showBadge.id) }

    @ViewBuilder private var icons: some View {
        Section {
            ForEach(Samples.printers.prefix(3)) { printer in
                NavigationLink(value: RowRoute(title: printer.name)) {
                    LabeledContent {
                        Text(context.text(printer.connector))
                    } label: {
                        tiled(context.text(printer.name), printer.systemImage, printer.color)
                    }
                }
                .badge(showsBadge && printer.id == "ender" ? 2 : 0)
                .accessibilityIdentifier(context.id("printer.\(printer.id)"))
            }
            ForEach(Samples.filaments.prefix(2)) { filament in
                NavigationLink(value: RowRoute(title: filament.name)) {
                    LabeledContent {
                        Text(filament.remaining, format: .percent.precision(.fractionLength(0)))
                    } label: {
                        tiled(context.text(filament.name), "circle.circle.fill", filament.color)
                    }
                }
            }
        } header: {
            Text(context.text("Things"))
        } footer: {
            Text(context.text("Printers and materials have an identity, so they get a color tile."))
        }
        Section {
            Button {} label: { flat(context.text("Add Printer"), "plus") }
                .accessibilityIdentifier(context.id("add"))
            Button {} label: { flat(context.text("Share"), "square.and.arrow.up") }
            Button {} label: { flat(context.text("Sort By"), "arrow.up.arrow.down") }
        } header: {
            Text(context.text("Actions"))
        } footer: {
            Text(context.text("Actions use flat symbols in one color."))
        }
    }

    @ViewBuilder private var values: some View {
        Section(context.text("Ender 3 Pro")) {
            LabeledContent(context.text("Nozzle"), value: ListSamples.celsius(215))
            LabeledContent(context.text("Bed"), value: ListSamples.celsius(60))
            LabeledContent(context.text("Connector"), value: context.text("Moonraker"))
            LabeledContent(context.text("Firmware"), value: "Klipper")
        }
        Section(context.text("Now printing")) {
            LabeledContent {
                Text(context.text("1 hr 12 min left"))
            } label: {
                if showsImage {
                    Label {
                        Text(context.text("tower.3mf"))
                        Text(context.text("Layer 84 of 200"))
                    } icon: {
                        IconTile(systemImage: "building.columns.fill", color: .red, size: .small)
                    }
                } else {
                    Text(context.text("tower.3mf"))
                    Text(context.text("Layer 84 of 200"))
                }
            }
            .badge(showsBadge ? Text(context.text("Live")) : nil)
        }
    }

    @ViewBuilder private var badges: some View {
        Section {
            NavigationLink(value: RowRoute(title: context.text("Queue"))) {
                tiled(context.text("Queue"), "tray.full.fill", .orange)
            }
            .badge(3)
            .accessibilityIdentifier(context.id("queue"))
            NavigationLink(value: RowRoute(title: context.text("Updates"))) {
                tiled(context.text("Updates"), "arrow.down.circle.fill", .blue)
            }
            .badge(Text(context.text("New")))
            NavigationLink(value: RowRoute(title: context.text("Failed prints"))) {
                tiled(context.text("Failed prints"), "exclamationmark.triangle.fill", .red)
            }
            .badge(showsBadge ? 1 : 0)
        } footer: {
            Text(context.text("A badge counts what's waiting; zero shows nothing."))
        }
    }

    @ViewBuilder private var ends: some View {
        Section {
            NavigationLink(value: RowRoute(title: context.text("Printer settings"))) {
                tiled(context.text("Printer settings"), "gearshape.fill", .gray)
            }
            .badge(showsBadge ? 1 : 0)
            .accessibilityIdentifier(context.id("goes-in-app"))
            Link(destination: Self.docs) {
                LabeledContent {
                    Image(systemName: "arrow.up.forward")
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                } label: {
                    tiled(context.text("Klipper documentation"), "book.fill", .green)
                }
            }
            .accessibilityHint(Text("Opens in Safari"))
            .accessibilityIdentifier(context.id("leaves-app"))
            LabeledContent {
                Text("0.4 mm")
            } label: {
                tiled(context.text("Nozzle size"), "circle.dotted", .orange)
            }
            .accessibilityIdentifier(context.id("read-only"))
        } footer: {
            Text(context.text("› goes somewhere in the app, ↗ leaves it, and a read-only value has no end."))
        }
    }

    /// A name and a subtitle that wraps to a second line before it's cut short.
    @ViewBuilder private var twoLine: some View {
        Section {
            ForEach(Samples.printers.prefix(4)) { printer in
                NavigationLink(value: RowRoute(title: printer.name)) {
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.name))
                            Text(subtitle(printer))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    } icon: {
                        if showsImage {
                            IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                        }
                    }
                }
                .badge(showsBadge && printer.id == "ender" ? 2 : 0)
                .accessibilityIdentifier(context.id("printer.\(printer.id)"))
            }
        } footer: {
            Text(context.text("The second line wraps once, then ends with …, so rows stay a steady height."))
        }
    }

    private func subtitle(_ printer: Samples.Printer) -> String {
        let state = ListSamples.state(printer, context)
        if let job = printer.job, let minutes = printer.minutesLeft {
            return context.text("\(state) · \(job) · \(ListSamples.duration(minutes)) left on \(printer.model)",
                                long: "\(state) · \(job) · \(ListSamples.duration(minutes)) left on \(printer.model), through \(printer.connector)")
        }
        return context.text("\(state) · \(printer.model) through \(printer.connector)")
    }

    /// Settings that end in their own control. Every toggle is explained (rule 25).
    @ViewBuilder private var accessories: some View {
        Section {
            Toggle(isOn: $light) {
                Text(context.text("Enclosure light"))
                Text(context.text("Turns on while a print runs."))
            }
            .accessibilityIdentifier(context.id("light"))
            Stepper(value: $copies, in: 1...12) {
                LabeledContent(context.text("Copies"), value: "\(copies)")
            }
            .accessibilityIdentifier(context.id("copies"))
            Picker(context.text("Material"), selection: $material) {
                ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text(context.text($0)).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier(context.id("material"))
        } header: {
            Text(context.text("Next print"))
        }
        Section {
            LabeledContent(context.text("Sort projects")) {
                Menu {
                    Picker(context.text("Sort projects"), selection: $sort) {
                        ForEach(["Name", "Date added", "Print time"], id: \.self) { Text(context.text($0)).tag($0) }
                    }
                    Divider()
                    Button(context.text("Show Folders First"), systemImage: "folder") {}
                } label: {
                    Text(context.text(sort))
                }
                .accessibilityIdentifier(context.id("sort"))
            }
        } footer: {
            Text(context.text("A menu in a row grows from the row and keeps the list in view."))
        }
    }

    /// Destructive rows sit in their own sections at the end, and ask first (rule 21).
    @ViewBuilder private var destructive: some View {
        Section {
            LabeledContent(context.text("Name"), value: context.text("Ender 3 Pro"))
            LabeledContent(context.text("Connector"), value: context.text("Moonraker"))
        }
        Section {
            Button(role: .destructive) {
                confirmsRemove = true
            } label: {
                flat(context.text("Remove Printer"), "trash")
            }
            .accessibilityIdentifier(context.id("remove"))
            .confirmationDialog(Text(context.text("Remove Ender 3 Pro?")), isPresented: $confirmsRemove, titleVisibility: .visible) {
                Button(context.text("Remove Printer"), role: .destructive) {}
                Button(context.text("Cancel"), role: .cancel) {}
            } message: {
                Text(context.text("Its print history stays. You can add it again at any time."))
            }
        } footer: {
            Text(context.text("Removing a printer forgets its address and key on this iPhone."))
        }
        Section {
            Button(context.text("Forget All Printers"), role: .destructive) {
                confirmsForget = true
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(context.id("forget"))
            .confirmationDialog(Text(context.text("Forget all printers?")), isPresented: $confirmsForget, titleVisibility: .visible) {
                Button(context.text("Forget All"), role: .destructive) {}
                Button(context.text("Cancel"), role: .cancel) {}
            } message: {
                Text(context.text("This can't be undone."))
            }
        }
    }

    @ViewBuilder private func tiled(_ title: String, _ symbol: String, _ color: Color) -> some View {
        if showsImage {
            Label {
                Text(title)
            } icon: {
                IconTile(systemImage: symbol, color: color, size: .small)
            }
        } else {
            Text(title)
        }
    }

    @ViewBuilder private func flat(_ title: String, _ symbol: String) -> some View {
        if showsImage { Label(title, systemImage: symbol) } else { Text(title) }
    }
}

// MARK: - Swipe actions

private struct SwipeStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var queue = ListSamples.items(5)
    @State private var pinned: Set<Int> = [0]
    @State private var removed: ListsUndoBanner.Removal?

    var body: some View {
        let rows = context.state == .empty || context.state == .error ? [] : queue
        NavigationStack {
            List {
                if !rows.isEmpty {
                    if context.variant == "pinned" {
                        pinnedSections(rows)
                    } else {
                        Section {
                            ForEach(rows) { item in
                                row(item)
                            }
                        } footer: {
                            Text(context.text("Swipe a row left or right, or touch and hold it."))
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listsContentState(context, isEmpty: rows.isEmpty, empty: .queue)
            .navigationTitle(context.text("Queue"))
            .toolbar {
                if queue.count < 5 {
                    Button(context.text("Reset"), systemImage: "arrow.counterclockwise") {
                        withAnimation { queue = ListSamples.items(5) }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if context.variant == "undo" {
                    ListsUndoBanner(context: context, removal: $removed) { removal in
                        withAnimation {
                            queue.insert(removal.item, at: min(removal.index, queue.count))
                        }
                    }
                }
            }
        }
        .onAppear {
            if presentsOnAppear, context.variant == "undo", context.state == .full, removed == nil, let last = queue.last {
                queue.removeLast()
                removed = ListsUndoBanner.Removal(item: last, index: queue.count, title: last.name(context))
            }
        }
    }

    private var fullSwipe: Bool { context.flag("full-swipe") }

    @ViewBuilder private func pinnedSections(_ rows: [ListSampleItem]) -> some View {
        let top = rows.filter { pinned.contains($0.id) }
        if !top.isEmpty {
            Section {
                ForEach(top) { row($0) }
            } header: {
                Label(context.text("Pinned"), systemImage: "pin.fill")
            }
        }
        Section {
            ForEach(rows.filter { !pinned.contains($0.id) }) { row($0) }
        } header: {
            Text(context.text("Up next"))
        } footer: {
            Text(context.text("Swipe right to pin a print above the queue."))
        }
    }

    private func row(_ item: ListSampleItem) -> some View {
        LabeledContent {
            Text(ListSamples.duration(item.model.minutes))
        } label: {
            Label {
                Text(item.name(context))
                Text(context.text(Samples.printers[item.id % 2 == 0 ? 0 : 1].name))
            } icon: {
                IconTile(systemImage: item.model.systemImage, color: item.model.color, size: .small)
            }
        }
        .badge(pinned.contains(item.id) && context.variant != "pinned" ? Text(Image(systemName: "pin.fill")) : nil)
        .swipeActions(edge: .leading, allowsFullSwipe: fullSwipe) {
            if hasPin { pinButton(item) }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: fullSwipe) {
            if context.variant == "undo" {
                removeButton(item)
                printNextButton(item)
            } else {
                printNextButton(item)
                removeButton(item)
            }
        }
        .contextMenu {
            printNextButton(item)
            if hasPin { pinButton(item) }
            Divider()
            removeButton(item)
        }
        .accessibilityIdentifier(context.id("row.\(item.id)"))
    }

    private var hasPin: Bool { context.variant == "both" || context.variant == "pinned" }

    private func printNextButton(_ item: ListSampleItem) -> some View {
        Button(context.text("Print Next"), systemImage: "arrow.up.to.line") {
            withAnimation {
                queue.removeAll { $0.id == item.id }
                queue.insert(item, at: 0)
            }
        }
    }

    private func pinButton(_ item: ListSampleItem) -> some View {
        let isPinned = pinned.contains(item.id)
        return Button(isPinned ? context.text("Unpin") : context.text("Pin"), systemImage: isPinned ? "pin.slash" : "pin") {
            withAnimation {
                if isPinned { pinned.remove(item.id) } else { pinned.insert(item.id) }
            }
        }
    }

    private func removeButton(_ item: ListSampleItem) -> some View {
        Button(context.text("Remove"), systemImage: "trash", role: .destructive) {
            guard let index = queue.firstIndex(where: { $0.id == item.id }) else { return }
            withAnimation { _ = queue.remove(at: index) }
            if context.variant == "undo" {
                removed = ListsUndoBanner.Removal(item: item, index: index, title: item.name(context))
            }
        }
    }
}

// MARK: - Selection and edit mode

private struct SelectionStage: View {
    let context: EntryContext
    @State private var models: [ListSampleItem]
    @State private var selection: Set<Int>
    @State private var single: Int? = 0
    @State private var editMode: EditMode
    @State private var confirmsDelete = false

    init(context: EntryContext) {
        self.context = context
        let models = ListSamples.items(context.state == .empty ? 0 : 8)
        _models = State(initialValue: models)
        switch context.variant {
        case "multi": _selection = State(initialValue: models.isEmpty ? [] : [0, 2])
        case "select-all": _selection = State(initialValue: Set(models.map(\.id)))
        default: _selection = State(initialValue: [])
        }
        _editMode = State(initialValue: context.variant == "single" || models.isEmpty ? .inactive : .active)
    }

    var body: some View {
        NavigationStack {
            Group {
                switch context.variant {
                case "single": singleList
                case "reorder": reorderList
                default: multiList
                }
            }
            .listStyle(.plain)
            .environment(\.editMode, $editMode)
            .listsContentState(context, isEmpty: models.isEmpty)
        }
    }

    private var isEditing: Bool { editMode.isEditing }
    private var allSelected: Bool { !models.isEmpty && selection.count == models.count }

    private var multiTitle: String {
        guard isEditing else { return context.text("Models") }
        return selection.isEmpty ? context.text("Select Items") : context.text("\(selection.count) Selected")
    }

    private var multiList: some View {
        List(models, selection: $selection) { item in
            ListsModelRow(item: item, context: context)
                .tag(item.id)
        }
        .navigationTitle(multiTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isEditing {
                ToolbarItem(placement: .topBarLeading) {
                    Button(allSelected ? context.text("Deselect All") : context.text("Select All")) {
                        withAnimation { selection = allSelected ? [] : Set(models.map(\.id)) }
                    }
                    .accessibilityIdentifier(context.id("select-all"))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
                    .disabled(models.isEmpty)
                    .accessibilityIdentifier(context.id("edit"))
            }
            if isEditing {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(context.text("Print"), systemImage: "printer") {}
                        .disabled(selection.isEmpty)
                        .accessibilityIdentifier(context.id("print"))
                    Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
                        .disabled(selection.isEmpty)
                    Spacer()
                    Button(context.text("Remove"), systemImage: "trash", role: .destructive) {
                        confirmsDelete = true
                    }
                    .disabled(selection.isEmpty)
                    .accessibilityIdentifier(context.id("delete"))
                }
            }
        }
        .confirmationDialog(context.text("Remove \(selection.count) from Recents?"), isPresented: $confirmsDelete,
                            titleVisibility: .visible) {
            Button(context.text("Remove"), role: .destructive) {
                withAnimation {
                    models.removeAll { selection.contains($0.id) }
                    selection = []
                }
            }
        } message: {
            Text(context.text("This removes them from Recents. The files stay in the projects folder."))
        }
        .onChange(of: isEditing) { _, editing in
            if !editing { selection = [] }
        }
    }

    private var singleList: some View {
        List(models, selection: $single) { item in
            ListsModelRow(item: item, context: context)
                .tag(item.id)
        }
        .safeAreaInset(edge: .bottom) {
            if let single, let item = models.first(where: { $0.id == single }) {
                Text(context.text("Selected: \(item.name(context))"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(Tokens.Spacing.s)
                    .accessibilityIdentifier(context.id("selected"))
            }
        }
        .navigationTitle(context.text("Models"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reorderList: some View {
        List {
            ForEach(models) { item in
                ListsModelRow(item: item, context: context)
            }
            .onMove { models.move(fromOffsets: $0, toOffset: $1) }
            .onDelete { models.remove(atOffsets: $0) }
        }
        .navigationTitle(context.text("Queue"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
                    .disabled(models.isEmpty)
                    .accessibilityIdentifier(context.id("edit"))
            }
        }
    }
}

// MARK: - Disclosure groups

private struct DisclosureStage: View {
    let context: EntryContext
    @State private var advancedOpen: Bool
    @State private var macrosOpen = false
    @State private var retracts = true
    @State private var arcs = false

    init(context: EntryContext) {
        self.context = context
        _advancedOpen = State(initialValue: context.variant != "collapsed")
    }

    var body: some View {
        NavigationStack {
            Group {
                if context.variant == "outline" { outline } else { disclosure }
            }
            .disabled(context.state == .disabled)
            .navigationTitle(context.variant == "outline" ? context.text("Projects") : context.text("Printer settings"))
        }
    }

    private var outline: some View {
        List {
            Section(context.text("iCloud Drive › Thingforge")) {
                OutlineGroup(ListSamples.folders, children: \.children) { folder in
                    Label(context.text(folder.name), systemImage: folder.systemImage)
                        .accessibilityIdentifier(context.id("folder.\(folder.id)"))
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var disclosure: some View {
        Form {
            Section {
                LabeledContent(context.text("Name"), value: context.text("Ender 3 Pro"))
                LabeledContent(context.text("Connector"), value: context.text("Moonraker"))
            }
            Section {
                DisclosureGroup(context.text("Advanced"), isExpanded: $advancedOpen) {
                    Toggle(context.text("Firmware retraction"), isOn: $retracts)
                    Toggle(context.text("Arc moves (G2/G3)"), isOn: $arcs)
                    DisclosureGroup(context.text("Macros"), isExpanded: $macrosOpen) {
                        LabeledContent(context.text("Start"), value: "PRINT_START")
                        LabeledContent(context.text("End"), value: "PRINT_END")
                    }
                }
                .accessibilityIdentifier(context.id("advanced"))
            } footer: {
                Text(context.text("Firmware retraction lets the printer retract instead of the G-code. Arc moves make curves smoother and files smaller."))
            }
        }
    }
}

// MARK: - Sections

private struct SectionsStage: View {
    let context: EntryContext
    @State private var notify = true
    @State private var sounds = false
    @State private var privateMode = true
    @State private var printersOpen = true
    @State private var projectsOpen = true
    @State private var placesOpen = false

    var body: some View {
        NavigationStack {
            Group {
                switch context.variant {
                case "collapsible": collapsible
                case "pinned": pinned
                default: headers
                }
            }
            .disabled(context.state == .disabled)
            .navigationTitle(title)
        }
    }

    private var title: String {
        switch context.variant {
        case "collapsible": context.text("Library")
        case "pinned": context.text("History")
        default: context.text("Settings")
        }
    }

    private var footers: Bool { context.flag("footer") }

    private var headers: some View {
        Form {
            Section {
                Toggle(context.text("Notify when done"), isOn: $notify)
                    .accessibilityIdentifier(context.id("notify"))
                Toggle(context.text("Play a sound"), isOn: $sounds)
            } header: {
                Text(context.text("Notifications"))
            } footer: {
                if footers {
                    Text(context.text("Get a notification when a print finishes or stops with an error.",
                                      long: "Get a notification on this iPhone when a print finishes, pauses for a filament change, or stops with an error."))
                }
            }
            .headerProminence(context.variant == "prominent" ? .increased : .standard)
            Section {
                Toggle(context.text("Keep projects on this device"), isOn: $privateMode)
            } header: {
                Text(context.text("Privacy"))
            } footer: {
                if footers {
                    Text(context.text("Models and slices stay on this iPhone and never go to a server."))
                }
            }
            .headerProminence(context.variant == "prominent" ? .increased : .standard)
        }
    }

    private var collapsible: some View {
        List {
            Section(isExpanded: $printersOpen) {
                ForEach(Samples.printers.prefix(3)) { printer in
                    Label(context.text(printer.name), systemImage: printer.systemImage)
                }
            } header: {
                Text(context.text("Printers"))
            }
            .accessibilityIdentifier(context.id("printers"))
            Section(isExpanded: $projectsOpen) {
                ForEach(Samples.models.prefix(4)) { model in
                    Label(context.text(model.name), systemImage: model.systemImage)
                }
            } header: {
                Text(context.text("Projects"))
            }
            Section(isExpanded: $placesOpen) {
                Label(context.text("iCloud Drive"), systemImage: "icloud")
                Label(context.text("On My iPhone"), systemImage: "iphone")
            } header: {
                Text(context.text("Places"))
            }
        }
        .listStyle(.sidebar)
    }

    /// Print history by day: each day's header stays at the top while its prints scroll under it.
    private var pinned: some View {
        let days = Array(Set(Samples.prints.map(\.date))).sorted(by: >)
        return List {
            ForEach(days, id: \.self) { day in
                Section {
                    ForEach(Samples.prints.filter { $0.date == day }) { print in
                        LabeledContent {
                            Text(context.text(print.outcome.rawValue.capitalized))
                        } label: {
                            Text(context.text(print.model))
                            Text(context.text("\(print.printer) · \(ListSamples.duration(print.minutes))"))
                        }
                    }
                    ForEach(Samples.models.prefix(3)) { model in
                        LabeledContent {
                            Text(context.text("Done"))
                        } label: {
                            Text(context.text(model.name))
                            Text(context.text("\(Samples.printers[0].name) · \(ListSamples.duration(model.minutes))"))
                        }
                    }
                } header: {
                    Text(Self.day(day))
                } footer: {
                    if footers, day == days.first {
                        Text(context.text("Prints are kept for a year."))
                    }
                }
            }
        }
        .listStyle(.plain)
        .accessibilityIdentifier(context.id("history"))
    }

    private static func day(_ iso: String) -> String {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return iso }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}
