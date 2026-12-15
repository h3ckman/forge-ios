// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Browse: a large "Gallery" with a subtitle that counts what's there; the horizontal menu
/// stuck under the bar; the nested View menu; Pinned; then one section per group.
struct BrowseView: View {
    @Environment(GalleryLibrary.self) private var library
    @Environment(GalleryRouter.self) private var router
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var library = library
        @Bindable var router = router
        let visible = library.visible(Registry.all)
        NavigationStack(path: $router.browsePath) {
            ScrollView {
                if visible.isEmpty {
                    FilteredEmptyState(title: Text("No Entries"),
                                       filters: library.activeFilters.map { Text($0) },
                                       clearTitle: Text("Clear Filters")) {
                        library.clearFilters()
                    }
                    .padding(.top, Tokens.Spacing.xxxl)
                } else {
                    LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                        let pins = visible.filter { library.isPinned($0.id) }
                        if !pins.isEmpty && !library.pinnedOnly {
                            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                                SectionHeader(Text("Pinned"), count: pins.count)
                                    .padding(.horizontal, Tokens.Spacing.l)
                                Shelf(pins, columns: shelfColumns) { entry in
                                    NavigationLink(value: EntryRoute(id: entry.id)) { EntryCard(entry: entry) }
                                        .buttonStyle(.plain)
                                        .entryContextMenu(entry)
                                }
                                .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
                            }
                        }
                        if library.sort == .group {
                            ForEach(EntryGroup.allCases) { group in
                                let entries = visible.filter { $0.group == group }
                                if !entries.isEmpty {
                                    GroupSection(group: group, entries: entries)
                                }
                            }
                        } else {
                            EntryCollection(entries: visible)
                                .padding(.horizontal, Tokens.Spacing.l)
                        }
                    }
                    .padding(.vertical, Tokens.Spacing.l)
                }
            }
            .measuresBrowse()
            .drawsPicturesWhenStill()
            .background(Backdrop.groupedBackground)
            .navigationTitle("Gallery")
            .navigationSubtitle(subtitle)
            .stickyBar {
                HorizontalMenu(GalleryLibrary.Shelf.allCases.map { shelf in
                    HorizontalMenu.Item(shelf, title: Text(shelf.name),
                                        count: Registry.all.filter(shelf.contains).count,
                                        accessibilityIdentifier: "browse.shelf.\(shelf.rawValue)")
                }, selection: $library.shelf)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { openSettings() }
                        .accessibilityIdentifier("browse.settings")
                }
                ToolbarItem(placement: .primaryAction) {
                    ViewMenu { router.whatsNewRequests += 1 }
                }
            }
            .galleryDestinations()
        }
    }

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var shelfColumns: Int { sizeClass == .regular ? 4 : 2 }

    private var subtitle: Text {
        let drafts = Registry.all.filter { $0.status == .draft }.count
        return Text("\(Registry.all.count) entries · \(drafts) drafts")
    }
}

/// A group's section on Browse: its header with a count and See All, then its cards.
private struct GroupSection: View {
    let group: EntryGroup
    let entries: [GalleryEntry]
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            SectionHeader(Text(group.name), count: entries.count) {
                NavigationLink(value: GroupRoute(group: group)) { Text("See All") }
                    .accessibilityIdentifier("browse.seeAll.\(group.rawValue)")
            }
            EntryCollection(entries: Array(entries.prefix(sizeClass == .regular ? 10 : 6)))
        }
        .padding(.horizontal, Tokens.Spacing.l)
    }
}

/// The View menu, nested on purpose: it's the Gallery's own nested-menu example.
private struct ViewMenu: View {
    @Environment(GalleryLibrary.self) private var library
    let openWhatsNew: @MainActor () -> Void

    var body: some View {
        @Bindable var library = library
        Menu {
            Picker(selection: $library.sort) {
                ForEach(GalleryLibrary.Sort.allCases) { sort in
                    Label { Text(sort.name) } icon: { Image(systemName: sort.systemImage) }.tag(sort)
                }
            } label: {
                Label("Sort By", systemImage: "arrow.up.arrow.down")
            }
            .pickerStyle(.menu)

            Picker(selection: $library.arrangement) {
                ForEach(GalleryLibrary.Arrangement.allCases) { arrangement in
                    Label { Text(arrangement.name) } icon: { Image(systemName: arrangement.systemImage) }.tag(arrangement)
                }
            } label: {
                Label("Show As", systemImage: "rectangle.grid.1x2")
            }
            .pickerStyle(.inline)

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
        } label: {
            Label("View", systemImage: library.isFiltered ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        .accessibilityIdentifier("browse.viewMenu")
    }
}

/// See All: every entry in one group.
struct GroupPage: View {
    let group: EntryGroup
    @Environment(GalleryLibrary.self) private var library

    var body: some View {
        let entries = library.visible(Registry.entries(in: group))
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
        .drawsPicturesWhenStill()
        .background(Backdrop.groupedBackground)
        .navigationTitle(Text(group.name))
        .navigationSubtitle(Text("\(entries.count) entries"))
    }
}
