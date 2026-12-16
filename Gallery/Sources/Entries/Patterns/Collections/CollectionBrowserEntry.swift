// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The collection browser (starter pattern 10): Library's models as a grid or list, filtered by
// the horizontal menu and search, sorted from the View menu, with select mode and context menus.

extension CollectionPatternEntries {
    static let collectionBrowser = GalleryEntry(
        id: "kit.collection-browser", name: "Collection Browser",
        summary: "A grid or list with filters, search and sort, select mode with bottom actions, and context menus with previews.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("grid", "Grid", note: "Touch and hold a card for its preview and menu; tap one to zoom into its page."),
                   Variant("list", "List"),
                   Variant("select", "Select Mode", note: "The title becomes the count; the bottom actions wake once something is selected."),
                   Variant("filtered", "Filtered"),
                   Variant("no-results", "No Results")],
        states: [.full, .empty, .loading, .error],
        controls: [.textLength, .choice("items", "Items", ["0", "1", "3", "8", "50", "500"], initial: "8"),
                   .choice("size", "Card size", ["Compact", "Regular", "Large"], initial: "Regular")],
        rules: [9, 11, 12, 19, 21, 22, 23, 42, 44, 47],
        builtFrom: ["CollectionBrowser", "CollectionViewMenu", ".sortOrderTitles(ascending:descending:)",
                    ".selectMode(_:selected:total:title:…)",
                    "HorizontalMenu", ".stickyBar", ".searchable(text:prompt:)", "FilteredEmptyState", "ModelCard", "NavigationLink(value:)",
                    ".buttonStyle(.card)", "List(selection:)", "EditMode", ".navigationDestination(for:)",
                    ".contextMenu(menuItems:preview:)", "ToolbarItemGroup(placement: .bottomBar)",
                    ".confirmationDialog", ".navigationSubtitle", ".zoomTransition(from:in:)"],
        usedIn: ["Library", "Discover (search results)", "Gallery: Browse and See All"],
        whenToUse: "The whole of one collection people browse, narrow and act on: Library's models, search results, a section's See All. Grid when pictures tell things apart, list when names and details do.",
        whenNotToUse: "A sample of a collection on a mixed page: use shelves. Settings or a handful of fixed rows: use a Form. Don't put actions for one item in the bottom bar: they go in its context menu or page.",
        motion: "Filters and sort reflow the grid; select mode slides the bottom bar up as the tab bar steps aside, and checks pop onto the cards. Touch and hold lifts a card into its preview; tapping zooms it into its page. With Reduce Motion the grid changes at once and pages cross-fade.",
        snippet: """
        CollectionBrowser(models, layout: layout, selection: $selection, isSelecting: isSelecting,
                          zoom: zoom, route: { $0 }) { model in
            ModelCard(…)
        } row: { model in
            ModelRow(model)
        } menu: { model in
            ModelMenu(model)
        } preview: { model in
            ModelPreview(model)
        }
        .selectMode($isSelecting, selected: selection.count, total: models.count, title: Text("Library"),
                    selectAll: { … }, deselectAll: { … }) {
            Button("Delete", systemImage: "trash", role: .destructive) { … }
        }
        .navigationDestination(for: Model.self) { model in
            ModelPage(model).zoomTransition(from: model.id, in: zoom)
        }
        """,
        stage: .screen,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        BrowserStage(context: context)
    }
}

private enum BrowserSort: String, Hashable, CaseIterable {
    case added, name, time
}

private struct BrowserStage: View {
    let context: EntryContext
    @State private var layout: CollectionLayout
    @State private var material: String
    @State private var query: String
    @State private var sort = BrowserSort.added
    @State private var ascending = false
    @State private var fitsOnly: Bool
    @State private var printedBefore = false
    @State private var isSelecting: Bool
    @State private var selection: Set<String>
    @State private var path: [Samples.Model] = []
    @State private var confirmsDelete = false
    @State private var retried = false
    @Namespace private var zoom

    init(context: EntryContext) {
        self.context = context
        let variant = context.variant
        _layout = State(initialValue: variant == "list" ? .list : .grid)
        _material = State(initialValue: variant == "filtered" ? "PLA" : (variant == "no-results" ? "TPU" : "all"))
        _query = State(initialValue: variant == "no-results" ? "vase" : "")
        _fitsOnly = State(initialValue: variant == "filtered")
        _isSelecting = State(initialValue: variant == "select")
        _selection = State(initialValue: variant == "select" ? ["benchy", "cube", "hook"] : [])
    }

    /// The library: none, the Items control's count, or the Sample data switch's.
    private var library: [Samples.Model] {
        guard context.state != .empty else { return [] }
        let base = Samples.models
        return (0..<context.itemCount).map { index in
            let model = base[index % base.count]
            let round = index / base.count
            guard round > 0 else { return model }
            return Samples.Model(id: "\(model.id)-\(round + 1)", name: "\(model.name) \(round + 1)", author: model.author,
                                 license: model.license, material: model.material, grams: model.grams, minutes: model.minutes,
                                 systemImage: model.systemImage, color: model.color, added: model.added)
        }
    }

    private static let materials = ["PLA", "PETG", "TPU", "PLA Silk"]

    private var shown: [Samples.Model] {
        let filtered = library.filter { model in
            (material == "all" || model.material == material)
                && (query.isEmpty || context.text(model.name).localizedCaseInsensitiveContains(query))
                && (!fitsOnly || Samples.fit(model) == .fits)
                && (!printedBefore || model.id.hasPrefix("benchy") || model.id.hasPrefix("bin"))
        }
        let sorted = filtered.sorted { a, b in
            switch sort {
            case .added: a.added < b.added
            case .name: a.name.localizedStandardCompare(b.name) == .orderedAscending
            case .time: a.minutes < b.minutes
            }
        }
        return ascending ? sorted : sorted.reversed()
    }

    private var cardSize: CardSize { CardSize(choice: context.choice("size")) }

    private var activeFilters: [Text] {
        var filters: [Text] = []
        if !query.isEmpty { filters.append(Text(verbatim: "“\(query)”")) }
        if material != "all" { filters.append(Text(context.text(material))) }
        if fitsOnly { filters.append(Text(context.text("Fits my printer"))) }
        if printedBefore { filters.append(Text(context.text("Printed before"))) }
        return filters
    }

    var body: some View {
        let shown = shown
        NavigationStack(path: $path) {
            content(shown)
                .background(Backdrop.groupedBackground)
                .navigationSubtitle(Text(context.text("\(shown.count) of \(library.count) models")))
                .stickyBar {
                    if !library.isEmpty && !isSelecting { filters }
                }
                .searchable(text: $query, prompt: Text(context.text("Search Library")))
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        CollectionViewMenu(layout: $layout, sort: $sort, ascending: $ascending,
                                           isFiltering: fitsOnly || printedBefore) {
                            sortOptions
                        } filters: {
                            Toggle(isOn: $fitsOnly) { Label(context.text("Fits My Printer"), systemImage: "checkmark.circle") }
                            Toggle(isOn: $printedBefore) { Label(context.text("Printed Before"), systemImage: "printer") }
                        }
                        .accessibilityIdentifier(context.id("view-menu"))
                    }
                }
                .selectMode($isSelecting, selected: selection.count, total: shown.count, title: Text(context.text("Library")),
                            selectAll: { selection = Set(shown.map(\.id)) }, deselectAll: { selection = [] }) {
                    Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
                    Spacer()
                    Button(context.text("Add to Queue"), systemImage: "text.line.last.and.arrowtriangle.forward") {}
                    Spacer()
                    Button(context.text("Move"), systemImage: "folder") {}
                    Spacer()
                    Button(context.text("Delete"), systemImage: "trash", role: .destructive) { confirmsDelete = true }
                        .confirmationDialog(context.text("Delete \(selection.count) models?"), isPresented: $confirmsDelete,
                                            titleVisibility: .visible) {
                            Button(context.text("Delete"), role: .destructive) {
                                selection = []
                                isSelecting = false
                            }
                        } message: {
                            Text(context.text("They're removed from Library on all your devices. Files in your projects folder stay."))
                        }
                }
                .navigationDestination(for: Samples.Model.self) { model in
                    CollectionModelPage(model: model, context: context)
                        .zoomTransition(from: model.id, in: zoom)
                }
                .onChange(of: isSelecting) { _, selecting in if !selecting { selection = [] } }
                .paced(value: shown.map(\.id), moves: true)
                .paced(value: layout, moves: true)
        }
    }

    @ViewBuilder private func content(_ shown: [Samples.Model]) -> some View {
        if context.state == .error && !retried {
            ContentUnavailableView {
                Label(context.text("Couldn't Open the Library"), systemImage: "exclamationmark.triangle")
            } description: {
                Text(context.text("The projects folder isn't available. It may be on a drive that isn't connected."))
            } actions: {
                Button(context.text("Retry"), systemImage: "arrow.clockwise") { retried = true }.actionButton(.primary)
            }
        } else if library.isEmpty {
            ContentUnavailableView {
                Label(context.text("No Models Yet"), systemImage: "cube")
            } description: {
                Text(context.text("Import a model, or save one from Discover."))
            } actions: {
                Button(context.text("Import a Model"), systemImage: "square.and.arrow.down") {}.buttonStyle(.borderedProminent)
            }
        } else if shown.isEmpty {
            FilteredEmptyState(title: Text(query.isEmpty ? context.text("No Matching Models") : context.text("No Results")),
                               filters: activeFilters, searching: !query.isEmpty,
                               clearTitle: Text(context.text("Clear Filters"))) {
                query = ""
                material = "all"
                fitsOnly = false
                printedBefore = false
            }
            .accessibilityIdentifier(context.id("no-results"))
        } else {
            CollectionBrowser(shown, layout: layout, selection: $selection, isSelecting: isSelecting,
                              minimumWidth: cardSize.minimumWidth, isLoading: context.state == .loading, zoom: zoom,
                              route: { $0 }) { model in
                SampleCards.model(model, context, size: cardSize)
                    .cardState(context.isOffline ? .offline : .normal)
            } row: { model in
                BrowserRow(model: model, context: context)
            } menu: { model in
                CollectionModelMenu(model: model, context: context, open: { path.append(model) })
            } preview: { model in
                CollectionModelPreview(model: model, context: context)
            }
            .accessibilityIdentifier(context.id(layout.rawValue))
        }
    }

    private var filters: some View {
        HorizontalMenu(selection: $material) {
            Text(context.text("All"))
                .tag("all")
                .menuCount(library.count)
                .accessibilityIdentifier(context.id("filter.all"))
            ForEach(Self.materials, id: \.self) { material in
                Text(context.text(material))
                    .tag(material)
                    .menuCount(library.filter { $0.material == material }.count)
                    .accessibilityIdentifier(context.id("filter.\(material)"))
            }
        }
    }

    @ViewBuilder private var sortOptions: some View {
        Label { Text(context.text("Date Added")) } icon: { Image(systemName: "calendar") }
            .tag(BrowserSort.added)
            .sortOrderTitles(ascending: Text(context.text("Oldest First")), descending: Text(context.text("Newest First")))
        Label { Text(context.text("Name")) } icon: { Image(systemName: "textformat") }
            .tag(BrowserSort.name)
            .sortOrderTitles(ascending: Text(context.text("A to Z")), descending: Text(context.text("Z to A")))
        Label { Text(context.text("Print Time")) } icon: { Image(systemName: "clock") }
            .tag(BrowserSort.time)
            .sortOrderTitles(ascending: Text(context.text("Shortest First")), descending: Text(context.text("Longest First")))
    }
}

/// A model as a list row: its picture, name, material and print time, and its license.
private struct BrowserRow: View {
    let model: Samples.Model
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            if !typeSize.isAccessibilitySize {
                CollectionArt.ModelThumbnail(model: model)
                    .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name)).textRole(.header).font(.body.weight(.medium))
                Text(context.text("\(model.material) · \(SampleCards.minutes(model.minutes)) · \(model.grams) g"))
                    .textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                CardMarks(collectionMarks(model, context: context, fit: true))
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Tokens.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }
}
