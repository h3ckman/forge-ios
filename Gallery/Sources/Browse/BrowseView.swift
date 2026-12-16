// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Browse: a large "Gallery" with a subtitle that counts what's there; the horizontal menu
/// stuck under the bar; the nested View menu, which also sizes the grid, frames its pictures
/// and sets the page's look; Pinned; then one section per group, as cards or as a list.
struct BrowseView: View {
    @Environment(GalleryLibrary.self) private var library
    @Environment(GalleryRouter.self) private var router
    @Environment(\.showSettings) private var showSettings

    var body: some View {
        @Bindable var library = library
        @Bindable var router = router
        let visible = library.visible(Registry.all)
        NavigationStack(path: $router.browsePath) {
            Group {
                if library.arrangement == .list && !visible.isEmpty {
                    BrowseList(entries: visible)
                } else {
                    ScrollView {
                        if visible.isEmpty {
                            FilteredEmptyState(title: Text("No Entries"),
                                               filters: library.activeFilters.map { Text($0) },
                                               clearTitle: Text("Clear Filters")) {
                                library.clearFilters()
                            }
                            .padding(.top, Tokens.Spacing.xxxl)
                        } else {
                            BrowseCards(entries: visible)
                        }
                    }
                }
            }
            .measuresBrowse()
            .drawsPicturesWhenStill()
            .browsePage()
            .navigationTitle("Gallery")
            .navigationSubtitle(subtitle)
            .stickyBar {
                HorizontalMenu(selection: $library.shelf) {
                    ForEach(GalleryLibrary.Shelf.allCases) { shelf in
                        Text(shelf.name)
                            .tag(shelf)
                            .menuCount(Registry.all.filter(shelf.contains).count)
                            .accessibilityIdentifier("browse.shelf.\(shelf.rawValue)")
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { showSettings() }
                        .accessibilityIdentifier("browse.settings")
                }
                ToolbarItem(placement: .primaryAction) {
                    ViewMenu { router.whatsNewRequests += 1 }
                }
            }
            .browseGrid()
            .galleryDestinations()
        }
    }

    private var subtitle: Text {
        let drafts = Registry.all.filter { $0.status == .draft }.count
        return Text("\(Registry.all.count) entries · \(drafts) drafts")
    }
}

/// Browse as cards: the Pinned shelf, then a section per group or one collection.
private struct BrowseCards: View {
    let entries: [GalleryEntry]
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.browseGrid) private var grid

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
            let pins = entries.filter { library.isPinned($0.id) }
            if !pins.isEmpty && !library.pinnedOnly {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    SectionHeader(Text("Pinned"), count: pins.count)
                        .padding(.horizontal, Tokens.Spacing.l)
                    Shelf(pins, columns: grid?.columns ?? 2) { entry in
                        NavigationLink(value: EntryRoute(id: entry.id)) { EntryCard(entry: entry) }
                            .buttonStyle(.card)
                            .entryContextMenu(entry)
                    }
                    .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
                }
            }
            if library.sort == .group {
                ForEach(EntryGroup.allCases) { group in
                    let inGroup = entries.filter { $0.group == group }
                    if !inGroup.isEmpty {
                        GroupSection(group: group, entries: inGroup)
                    }
                }
            } else {
                EntryCollection(entries: entries)
                    .padding(.horizontal, Tokens.Spacing.l)
            }
        }
        .padding(.vertical)
    }
}

/// Browse as a list: Pinned, then a section per group with its count and See All, or one section.
private struct BrowseList: View {
    let entries: [GalleryEntry]
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.browseGrid) private var grid

    var body: some View {
        List {
            let pins = entries.filter { library.isPinned($0.id) }
            if !pins.isEmpty && !library.pinnedOnly {
                Section {
                    EntryRows(entries: pins)
                } header: {
                    Text("\(Text("Pinned")) · \(pins.count)")
                }
            }
            if library.sort == .group {
                ForEach(EntryGroup.allCases) { group in
                    let inGroup = entries.filter { $0.group == group }
                    if !inGroup.isEmpty {
                        Section {
                            EntryRows(entries: Array(inGroup.prefix(grid?.sectionLength ?? 6)))
                        } header: {
                            HStack {
                                Text("\(Text(group.name)) · \(inGroup.count)")
                                Spacer()
                                NavigationLink(value: GroupRoute(group: group)) { Text("See All") }
                                    .accessibilityIdentifier("browse.seeAll.\(group.rawValue)")
                            }
                        }
                    }
                }
            } else {
                Section { EntryRows(entries: entries) }
            }
        }
        .scrollContentBackground(.hidden)
    }
}

/// A group's section on Browse: its header with a count and See All, then its cards.
private struct GroupSection: View {
    let group: EntryGroup
    let entries: [GalleryEntry]
    @Environment(\.browseGrid) private var grid

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            SectionHeader(Text(group.name), count: entries.count) {
                NavigationLink(value: GroupRoute(group: group)) { Text("See All") }
                    .accessibilityIdentifier("browse.seeAll.\(group.rawValue)")
            }
            EntryCollection(entries: Array(entries.prefix(grid?.sectionLength ?? 6)))
        }
        .padding(.horizontal, Tokens.Spacing.l)
    }
}

/// The View menu, nested on purpose: it's the Gallery's own nested-menu example. As in
/// Photos and Files, one menu holds how the page looks (zoom, Show As, Thumbnails) and what it
/// shows (sort, filters), behind a More button.
private struct ViewMenu: View {
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.browseGrid) private var grid
    let openWhatsNew: @MainActor () -> Void

    var body: some View {
        @Bindable var library = library
        Menu {
            // Stays open, so the grid can be watched changing behind it.
            ControlGroup {
                Button("Zoom Out", systemImage: "minus.magnifyingglass") {
                    if let grid { library.setColumns(grid.zoomedOut, for: grid) }
                }
                .disabled(library.arrangement != .grid || grid?.canZoomOut != true)
                Button("Zoom In", systemImage: "plus.magnifyingglass") {
                    if let grid { library.setColumns(grid.zoomedIn, for: grid) }
                }
                .disabled(library.arrangement != .grid || grid?.canZoomIn != true)
            }
            .menuActionDismissBehavior(.disabled)

            Picker(selection: $library.arrangement) {
                ForEach(GalleryLibrary.Arrangement.allCases) { arrangement in
                    Label { Text(arrangement.name) } icon: { Image(systemName: arrangement.systemImage) }.tag(arrangement)
                }
            } label: {
                Label("Show As", systemImage: "rectangle.grid.1x2")
            }
            .pickerStyle(.inline)

            Picker(selection: $library.sort) {
                ForEach(GalleryLibrary.Sort.allCases) { sort in
                    Label { Text(sort.name) } icon: { Image(systemName: sort.systemImage) }.tag(sort)
                }
            } label: {
                Label("Sort By", systemImage: "arrow.up.arrow.down")
            }
            .pickerStyle(.menu)

            Menu {
                Picker(selection: $library.thumbnails) {
                    ForEach(GalleryLibrary.Thumbnails.allCases) { thumbnails in
                        Label { Text(thumbnails.name) } icon: { Image(systemName: thumbnails.systemImage) }.tag(thumbnails)
                    }
                } label: {
                    Text("Thumbnails")
                }
                .pickerStyle(.inline)
                Toggle("Edge to Edge", systemImage: "rectangle.portrait.topthird.inset.filled", isOn: $library.edgeToEdge)
                    .disabled(library.thumbnails == .off)
            } label: {
                Label("Thumbnails", systemImage: "photo.on.rectangle")
            }

            Menu {
                Section("Platform") {
                    ForEach(Platform.allCases) { platform in
                        Toggle(isOn: Binding(get: { library.platforms.contains(platform) },
                                             set: { if $0 { library.platforms.insert(platform) } else { library.platforms.remove(platform) } })) {
                            Text(platform.name)
                        }
                    }
                }
                Section("Status") {
                    ForEach(Status.allCases) { status in
                        Toggle(isOn: Binding(get: { library.statuses.contains(status) },
                                             set: { if $0 { library.statuses.insert(status) } else { library.statuses.remove(status) } })) {
                            Label { Text(status.name) } icon: { Image(systemName: status.systemImage) }
                        }
                    }
                }
                Toggle("Has Open Issues", systemImage: "exclamationmark.bubble", isOn: $library.hasOpenIssues)
                if library.isFiltered {
                    Button("Clear Filters", systemImage: "xmark.circle", role: .destructive) { library.clearFilters() }
                }
            } label: {
                Label("Filter", systemImage: "line.3.horizontal.decrease")
            }

            Toggle("Pinned Only", systemImage: "pin", isOn: $library.pinnedOnly)

            Divider()
            Button("What's New", systemImage: "sparkles") { openWhatsNew() }

            Section("Appearance") {
                Picker(selection: $library.cardEdge) {
                    ForEach(CardEdge.allCases) { edge in
                        Label { Text(edge.name) } icon: { Image(systemName: edge.systemImage) }.tag(edge)
                    }
                } label: {
                    Label("Card Style", systemImage: "rectangle.on.rectangle")
                }
                .pickerStyle(.menu)
                Picker(selection: $library.background) {
                    ForEach(GalleryLibrary.Background.allCases) { background in
                        Label { Text(background.name) } icon: { Image(systemName: background.systemImage) }.tag(background)
                    }
                } label: {
                    Label("Background", systemImage: "square.fill.on.square")
                }
                .pickerStyle(.menu)
            }
        } label: {
            Label("View", systemImage: "ellipsis")
        }
        // The filters that are on, which the More symbol can't show.
        .badge(library.activeFilters.count)
        .accessibilityIdentifier("browse.viewMenu")
    }
}

/// See All: every entry in one group.
struct GroupPage: View {
    let group: EntryGroup
    @Environment(GalleryLibrary.self) private var library

    var body: some View {
        let entries = library.visible(Registry.entries(in: group))
        Group {
            if library.arrangement == .list && !entries.isEmpty {
                List {
                    Section { EntryRows(entries: entries) }
                }
                .scrollContentBackground(.hidden)
            } else {
                ScrollView {
                    if entries.isEmpty {
                        FilteredEmptyState(title: Text("No Entries"), filters: library.activeFilters.map { Text($0) },
                                           clearTitle: Text("Clear Filters")) { library.clearFilters() }
                            .padding(.top, Tokens.Spacing.xxxl)
                    } else {
                        EntryCollection(entries: entries)
                            .padding(Tokens.Spacing.l)
                    }
                }
            }
        }
        .browseGrid()
        .drawsPicturesWhenStill()
        .browsePage()
        .navigationTitle(Text(group.name))
        .navigationSubtitle(Text("\(entries.count) entries"))
    }
}
