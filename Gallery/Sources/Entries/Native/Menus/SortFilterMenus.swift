// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let sortFilterMenus = GalleryEntry(
        id: "native.sort-filter-menus", name: "Sort and filter menus",
        summary: "How a list is ordered and narrowed, from one button in the toolbar.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("view", "One View menu"),
            Variant("apart", "Sort and Filter apart"),
            Variant("direction", "Sort with a direction"),
        ],
        states: [.full, .empty, .loading],
        controls: [.textLength, .toggle("filtered", "Start filtered", false),
                   .toggle("clear", "Offer Clear Filters", true)],
        rules: [19, 20, 22, 42, 43],
        builtFrom: ["Menu", "Picker in a Menu", ".pickerStyle(.menu)", ".pickerStyle(.inline)", "Menu (submenu)",
                    "Section", "Toggle in a Menu", "Button(role: .destructive)", "ToolbarItem(placement: .primaryAction)",
                    ".contentTransition(.symbolEffect(.replace))", "ContentUnavailableView", "FilteredEmptyState (ForgeUI)"],
        usedIn: ["Projects (models)", "Discover (results)", "Printer (history)", "The Gallery's Browse"],
        whenToUse: """
            A list people reorder or narrow: models, prints, search results. One View menu in the toolbar holds \
            the sort as a submenu that shows its value, the layout as checkmarks, and the filters in a submenu of \
            toggles grouped by kind, with Clear Filters last once anything is filtered. The button's symbol fills \
            while a filter is on, so a shorter list is never a mystery. Sort and Filter go apart when both are used \
            often; a sort that can flip shows its direction on the chosen item.
            """,
        whenNotToUse: """
            Switching between different things (tabs or a segmented control), a search (the search field), or \
            filters people change on every visit, which belong on screen as chips or a scope bar.
            """,
        motion: """
            The menu grows from the toolbar button and its submenus slide in over it; the list reorders with a \
            spring and the button's symbol swaps to its filled form. With Reduce Motion the menu fades and the \
            list changes in place.
            """,
        snippet: """
            Menu {
                Picker("Sort By", systemImage: "arrow.up.arrow.down", selection: $sort) { … }
                    .pickerStyle(.menu)
                Picker("Show As", selection: $layout) { … }
                    .pickerStyle(.inline)
                Menu("Filter", systemImage: "line.3.horizontal.decrease") {
                    Section("Material") { ForEach(materials) { Toggle($0.name, isOn: …) } }
                    if isFiltered { Button("Clear Filters", role: .destructive) { … } }
                }
            } label: {
                Label("View", systemImage: isFiltered ? "line.3.horizontal.decrease.circle.fill"
                                                      : "line.3.horizontal.decrease.circle")
            }
            """,
        stage: .inline(minHeight: 420)
    ) { context in
        SortFilterStage(context: context)
            .id("\(context.variant).\(context.state.rawValue).\(context.flag("filtered"))")
    }
}

private struct SortFilterStage: View {
    enum Sort: String, CaseIterable, Identifiable {
        case added = "Date Added", name = "Name", time = "Print Time", weight = "Filament"
        var id: String { rawValue }
        var systemImage: String {
            switch self {
            case .added: "calendar"
            case .name: "textformat"
            case .time: "clock"
            case .weight: "scalemass"
            }
        }
    }

    enum Layout: String, CaseIterable, Identifiable {
        case list = "List", compact = "Compact"
        var id: String { rawValue }
        var systemImage: String { self == .list ? "list.bullet" : "list.dash" }
    }

    let context: EntryContext
    @Environment(\.forgeMotion) private var motion
    @State private var sort = Sort.added
    @State private var ascending = false
    @State private var layout = Layout.list
    @State private var materials: Set<String>
    @State private var licenses: Set<String> = []
    @State private var printableOnly = false

    private static let allMaterials = ["PLA", "PETG", "TPU", "PLA Silk"]
    private static let allLicenses = ["CC0", "CC BY 4.0", "MIT"]

    init(context: EntryContext) {
        self.context = context
        _materials = State(initialValue: context.flag("filtered") ? ["TPU"] : [])
    }

    private var isFiltered: Bool { !materials.isEmpty || !licenses.isEmpty || printableOnly }

    private var models: [Samples.Model] {
        guard context.state != .empty else { return [] }
        let filtered = Samples.models.filter { model in
            (materials.isEmpty || materials.contains(model.material))
                && (licenses.isEmpty || licenses.contains(model.license))
                && (!printableOnly || model.minutes <= 60)
        }
        let sorted: [Samples.Model] = switch sort {
        case .added: filtered.sorted { $0.added > $1.added }
        case .name: filtered.sorted { $0.name < $1.name }
        case .time: filtered.sorted { $0.minutes > $1.minutes }
        case .weight: filtered.sorted { $0.grams > $1.grams }
        }
        return ascending ? sorted.reversed() : sorted
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(context.text("Models"))
                .navigationSubtitle(subtitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .formsStageHeight(420)
        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
        .frame(maxWidth: 520)
    }

    private var subtitle: String {
        switch context.state {
        case .empty: context.text("No models")
        case .loading: context.text("Reading the folder…")
        default:
            isFiltered ? context.text("\(models.count) of \(Samples.models.count) · filtered")
                : context.text("\(models.count) models · by \(sort.rawValue)")
        }
    }

    @ViewBuilder private var content: some View {
        if context.state == .empty {
            ContentUnavailableView {
                Label(context.text("No Models"), systemImage: "cube")
            } description: {
                Text(context.text("Models you import show up here, ready to sort and filter."))
            } actions: {
                Button(context.text("Import a Model")) {}
                    .buttonStyle(.borderedProminent)
            }
        } else if models.isEmpty {
            FilteredEmptyState(title: Text(context.text("No Matching Models")), filters: activeFilters.map { Text($0) },
                               clearTitle: Text(context.text("Clear Filters"))) { clear() }
        } else {
            List(models) { model in
                row(model)
            }
            .listStyle(.plain)
            .redacted(reason: context.state == .loading ? .placeholder : [])
            .animation(motion.resolve(.forge()), value: models.map(\.id))
        }
    }

    private var activeFilters: [String] {
        materials.sorted().map { context.text($0) } + licenses.sorted().map { context.text($0) }
            + (printableOnly ? [context.text("Under an hour")] : [])
    }

    @ViewBuilder private func row(_ model: Samples.Model) -> some View {
        if layout == .compact {
            Label(context.text(model.name), systemImage: model.systemImage)
        } else {
            HStack(spacing: Tokens.Spacing.m) {
                IconTile(systemImage: model.systemImage, color: model.color, size: .small)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(model.name))
                    Text("\(model.material) · \(model.minutes) min · \(model.grams) g")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: The toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        switch context.variant {
        case "apart":
            ToolbarItemGroup(placement: .primaryAction) {
                sortMenu
                filterMenu(label: true)
            }
        case "direction":
            ToolbarItem(placement: .primaryAction) { directionMenu }
        default:
            ToolbarItem(placement: .primaryAction) { viewMenu }
        }
    }

    private var filterSymbol: String {
        isFiltered ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle"
    }

    /// The Gallery's own View menu, with Thingforge's models: sort, layout and filters in one.
    private var viewMenu: some View {
        Menu {
            sortPicker.pickerStyle(.menu)
            layoutPicker
            filterMenu(label: false)
            Toggle(isOn: $printableOnly) {
                Label(context.text("Under an Hour"), systemImage: "timer")
            }
        } label: {
            Label(context.text("View"), systemImage: filterSymbol)
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityIdentifier(context.id("view-menu"))
    }

    private var sortPicker: some View {
        Picker(selection: $sort) {
            ForEach(Sort.allCases) { sort in
                Label(context.text(sort.rawValue), systemImage: sort.systemImage).tag(sort)
            }
        } label: {
            Label {
                Text(context.text("Sort By"))
                Text(context.text(sort.rawValue))
            } icon: {
                Image(systemName: "arrow.up.arrow.down")
            }
        }
    }

    private var layoutPicker: some View {
        Picker(context.text("Show As"), selection: $layout) {
            ForEach(Layout.allCases) { layout in
                Label(context.text(layout.rawValue), systemImage: layout.systemImage).tag(layout)
            }
        }
        .pickerStyle(.inline)
    }

    @ViewBuilder private var filterItems: some View {
        Section(context.text("Material")) {
            ForEach(Self.allMaterials, id: \.self) { material in
                Toggle(context.text(material), isOn: member(material, of: $materials))
            }
        }
        Section(context.text("License")) {
            ForEach(Self.allLicenses, id: \.self) { license in
                Toggle(context.text(license), isOn: member(license, of: $licenses))
            }
            Button {} label: {
                Label {
                    Text(context.text("No Derivatives"))
                    Text(context.text("Hidden: these can't be edited in Design"))
                } icon: {
                    Image(systemName: "nosign")
                }
            }
            .disabled(true)
        }
        if isFiltered && context.flag("clear") {
            Section {
                Button(context.text("Clear Filters"), systemImage: "xmark.circle", role: .destructive) { clear() }
                    .accessibilityIdentifier(context.id("clear"))
            }
        }
    }

    @ViewBuilder private func filterMenu(label standalone: Bool) -> some View {
        if standalone {
            Menu {
                filterItems
                Section {
                    Toggle(isOn: $printableOnly) {
                        Label(context.text("Under an Hour"), systemImage: "timer")
                    }
                }
            } label: {
                Label(context.text("Filter"), systemImage: filterSymbol)
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityIdentifier(context.id("filter"))
        } else {
            Menu {
                filterItems
            } label: {
                Label {
                    Text(context.text("Filter"))
                    if isFiltered { Text(context.text("\(activeFilters.count) on")) }
                } icon: {
                    Image(systemName: "line.3.horizontal.decrease")
                }
            }
        }
    }

    private var sortMenu: some View {
        Menu {
            Picker(context.text("Sort By"), selection: $sort) {
                ForEach(Sort.allCases) { sort in
                    Label(context.text(sort.rawValue), systemImage: sort.systemImage).tag(sort)
                }
            }
            .pickerStyle(.inline)
            Picker(context.text("Order"), selection: $ascending) {
                Text(context.text("Ascending")).tag(true)
                Text(context.text("Descending")).tag(false)
            }
            .pickerStyle(.inline)
            layoutPicker
        } label: {
            Label(context.text("Sort"), systemImage: "arrow.up.arrow.down")
        }
        .accessibilityIdentifier(context.id("sort"))
    }

    /// Choosing the current sort again flips its direction; the chosen item shows which way.
    private var directionMenu: some View {
        Menu {
            Section(context.text("Sort By")) {
                ForEach(Sort.allCases) { option in
                    Toggle(isOn: Binding(get: { sort == option }, set: { _ in choose(option) })) {
                        Label(context.text(option.rawValue),
                              systemImage: sort == option ? (ascending ? "chevron.up" : "chevron.down") : option.systemImage)
                    }
                }
            }
            layoutPicker
            filterMenu(label: false)
        } label: {
            Label(context.text("Sort"), systemImage: isFiltered ? "arrow.up.arrow.down.circle.fill" : "arrow.up.arrow.down.circle")
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityIdentifier(context.id("direction"))
    }

    private func choose(_ option: Sort) {
        if sort == option {
            ascending.toggle()
        } else {
            sort = option
            ascending = option == .name
        }
    }

    private func clear() {
        materials = []
        licenses = []
        printableOnly = false
    }

    private func member(_ value: String, of set: Binding<Set<String>>) -> Binding<Bool> {
        Binding(get: { set.wrappedValue.contains(value) },
                set: { on in if on { set.wrappedValue.insert(value) } else { set.wrappedValue.remove(value) } })
    }
}
