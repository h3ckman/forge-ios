// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

private enum LibrarySort: String, Hashable {
    case added, name, time
}

/// The Library tab: everything kept, as the collection browser. The horizontal menu switches
/// All · Models · Prints · Captures; search and the View menu narrow and sort; touch and hold
/// for a preview and menu; Select picks several for Share and Delete in the bottom bar.
struct LibraryPage: View {
    let context: EntryContext
    @State private var items: [LibraryItem]
    @State private var kind = LibraryItem.Kind.all
    @State private var query = ""
    @State private var layout = CollectionLayout.grid
    @State private var sort = LibrarySort.added
    @State private var ascending = false
    @State private var isSelecting = false
    @State private var selection: Set<String> = []
    @State private var path: [LibraryItem] = []
    @State private var confirmsDelete = false
    @State private var deleting: LibraryItem?
    @State private var confirmsDeleteItem = false
    @Namespace private var zoom

    init(context: EntryContext) {
        self.context = context
        _items = State(initialValue: context.libraryItems)
    }

    private var shown: [LibraryItem] {
        let filtered = items.filter { item in
            (kind == .all || item.kind == kind)
                && (query.isEmpty || context.text(item.model.name).localizedCaseInsensitiveContains(query))
        }
        let sorted = filtered.sorted { a, b in
            switch sort {
            case .added: a.added < b.added
            case .name: a.model.name.localizedStandardCompare(b.model.name) == .orderedAscending
            case .time: a.minutes < b.minutes
            }
        }
        return ascending ? sorted : sorted.reversed()
    }

    var body: some View {
        let shown = shown
        NavigationStack(path: $path) {
            content(shown)
                .background(Backdrop.groupedBackground)
                .navigationSubtitle(Text(context.text("\(shown.count) of \(items.count) items")))
                .stickyBar {
                    if !items.isEmpty && !isSelecting { kinds }
                }
                // Library's own filter, under the title and above the chips: a field beside what it
                // filters, not a second search in the bar (HIG Search fields). It comes in on a pull,
                // as Mail's and Notes' do; always shown, it takes the large title's place on iPad.
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic),
                            prompt: Text(context.text("Search Library")))
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        CollectionViewMenu(layout: $layout, sort: $sort, ascending: $ascending) { sortOptions }
                            .accessibilityIdentifier(context.id("view-menu"))
                    }
                }
                .settingsButton(context, isHidden: isSelecting)
                .selectMode($isSelecting, selected: selection.count, total: shown.count, title: Text(context.text("Library")),
                            selectAll: { selection = Set(shown.map(\.id)) }, deselectAll: { selection = [] }) {
                    ShareLink(item: selectedNames) {
                        Label(context.text("Share"), systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier(context.id("share"))
                    Spacer()
                    Button(context.text("Delete"), systemImage: "trash", role: .destructive) { confirmsDelete = true }
                        .accessibilityIdentifier(context.id("delete"))
                        .confirmationDialog(Text(context.text("Delete \(selection.count) items?")), isPresented: $confirmsDelete,
                                            titleVisibility: .visible) {
                            Button(context.text("Delete"), role: .destructive) {
                                items.removeAll { selection.contains($0.id) }
                                selection = []
                                isSelecting = false
                            }
                        } message: {
                            Text(context.text("They're removed from Library on all your devices. Files in your projects folder stay."))
                        }
                }
                .navigationDestination(for: LibraryItem.self) { item in
                    SceneModelPage(model: item.model, context: context)
                        .zoomTransition(from: item.id, in: zoom)
                }
                .confirmationDialog(Text(context.text("Delete \(deleting.map { context.text($0.model.name) } ?? "")?")),
                                    isPresented: $confirmsDeleteItem,
                                    titleVisibility: .visible, presenting: deleting) { item in
                    Button(context.text("Delete"), role: .destructive) { items.removeAll { $0.id == item.id } }
                } message: { _ in
                    Text(context.text("It's removed from Library on all your devices. Files in your projects folder stay."))
                }
                .onChange(of: isSelecting) { _, selecting in if !selecting { selection = [] } }
                .paced(value: shown.map(\.id))
                .paced(value: layout)
        }
    }

    private var selectedNames: String {
        items.filter { selection.contains($0.id) }.map { context.text($0.model.name) }.joined(separator: "\n")
    }

    @ViewBuilder private func content(_ shown: [LibraryItem]) -> some View {
        if items.isEmpty {
            ContentUnavailableView {
                Label(context.text("Library Is Empty"), systemImage: "books.vertical")
            } description: {
                Text(context.text("Models you save from Discover, your prints and your captures gather here."))
            } actions: {
                Button(context.text("Import a Model"), systemImage: "square.and.arrow.down") {}.actionButton(.primary)
            }
        } else if shown.isEmpty {
            FilteredEmptyState(title: Text(query.isEmpty ? context.text("Nothing Here Yet") : context.text("No Results")),
                               filters: activeFilters, searching: !query.isEmpty,
                               clearTitle: Text(context.text(query.isEmpty ? "Show All" : "Clear Search"))) {
                query = ""
                kind = .all
            }
            .accessibilityIdentifier(context.id("no-results"))
        } else {
            CollectionBrowser(shown, layout: layout, selection: $selection, isSelecting: isSelecting, zoom: zoom,
                              route: { $0 }) { item in
                card(item)
            } row: { item in
                row(item)
            } menu: { item in
                menu(item)
            } preview: { item in
                CollectionModelPreview(model: item.model, context: context)
            }
            .accessibilityIdentifier(context.id(layout.rawValue))
        }
    }

    private var activeFilters: [Text] {
        var filters: [Text] = []
        if !query.isEmpty { filters.append(Text(verbatim: "“\(query)”")) }
        if kind != .all { filters.append(Text(context.text(kind.title))) }
        return filters
    }

    private var kinds: some View {
        HorizontalMenu(selection: $kind) {
            ForEach(LibraryItem.Kind.allCases, id: \.self) { kind in
                Label { Text(context.text(kind.title)) } icon: { Image(systemName: kind.systemImage) }
                    .tag(kind)
                    .menuCount(kind == .all ? items.count : items.filter { $0.kind == kind }.count)
                    .accessibilityIdentifier(context.id("kind.\(kind.rawValue)"))
            }
        }
    }

    @ViewBuilder private var sortOptions: some View {
        Label { Text(context.text("Date Added")) } icon: { Image(systemName: "calendar") }
            .tag(LibrarySort.added)
            .sortOrderTitles(ascending: Text(context.text("Oldest First")), descending: Text(context.text("Newest First")))
        Label { Text(context.text("Name")) } icon: { Image(systemName: "textformat") }
            .tag(LibrarySort.name)
            .sortOrderTitles(ascending: Text(context.text("A to Z")), descending: Text(context.text("Z to A")))
        Label { Text(context.text("Print Time")) } icon: { Image(systemName: "clock") }
            .tag(LibrarySort.time)
            .sortOrderTitles(ascending: Text(context.text("Shortest First")), descending: Text(context.text("Longest First")))
    }

    // MARK: Items

    @ViewBuilder private func card(_ item: LibraryItem) -> some View {
        switch item.kind {
        case .prints:
            let print = item.print
            MediaCard(title: Text(context.text(item.model.name)),
                      subtitle: Text(context.text("\(print.map { outcome($0) } ?? "") · \(print?.printer ?? "")")),
                      duration: Text(Duration.seconds(Samples.timelapseSeconds(item.model)), format: .time(pattern: .minuteSecond))) {
                CollectionArt.CameraStill(color: item.model.color, progress: print?.outcome == .done ? 1 : 0.4)
            }
        case .captures:
            ModelCard(title: Text(context.text(item.model.name)), source: Text(context.text(item.model.author)),
                      marks: [CardMark(id: "capture", title: Text(context.text("Capture")), systemImage: "camera.viewfinder")]) {
                CollectionArt.ModelThumbnail(model: item.model)
            }
        default:
            SampleCards.model(item.model, context)
        }
    }

    private func row(_ item: LibraryItem) -> some View {
        MediaRow(Text(context.text(item.model.name)), subtitle: Text(context.text(subtitle(item))), chips: chips(item)) {
            if item.kind == .prints {
                CollectionArt.CameraStill(color: item.model.color, progress: item.print?.outcome == .done ? 1 : 0.4)
            } else {
                CollectionArt.ModelThumbnail(model: item.model)
            }
        }
    }

    private func subtitle(_ item: LibraryItem) -> String {
        switch item.kind {
        case .prints: "\(item.print?.printer ?? "") · \(context.date(item.added))"
        default: "\(item.model.author) · \(context.date(item.added))"
        }
    }

    private func chips(_ item: LibraryItem) -> [RowChip] {
        switch item.kind {
        case .prints:
            let failed = item.print?.outcome != .done
            return [RowChip(id: "outcome", title: Text(context.text(item.print.map { outcome($0) } ?? "")),
                            systemImage: failed ? "xmark.circle" : "checkmark.circle"),
                    RowChip(id: "time", title: Text(context.sceneDuration(minutes: item.minutes)), systemImage: "clock")]
        case .captures:
            return [RowChip(id: "capture", title: Text(context.text("Capture")), systemImage: "camera.viewfinder")]
        default:
            return [RowChip(id: "material", title: Text(verbatim: item.model.material)),
                    RowChip(id: "license", title: Text(verbatim: item.model.license), systemImage: "c.circle")]
        }
    }

    private func outcome(_ print: Samples.Print) -> String {
        switch print.outcome {
        case .done: context.text("Finished")
        case .failed: context.text("Failed")
        case .canceled: context.text("Canceled")
        }
    }

    @ViewBuilder private func menu(_ item: LibraryItem) -> some View {
        if item.kind == .prints {
            Button(context.text("Open the Model"), systemImage: "arrow.up.forward.square") { path.append(item) }
            Button(context.text("Print Again"), systemImage: "arrow.clockwise") {}
            Button(context.text("Share Timelapse"), systemImage: "square.and.arrow.up") {}
            Divider()
            Button(context.text("Delete"), systemImage: "trash", role: .destructive) { delete(item) }
        } else {
            Button(context.text("Open"), systemImage: "arrow.up.forward.square") { path.append(item) }
            Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
            Button(context.text("Add to Queue"), systemImage: "text.line.last.and.arrowtriangle.forward") {}
            Divider()
            Button(context.text("Delete"), systemImage: "trash", role: .destructive) { delete(item) }
        }
    }

    /// Asks before deleting (rule 21).
    private func delete(_ item: LibraryItem) {
        deleting = item
        confirmsDeleteItem = true
    }
}
