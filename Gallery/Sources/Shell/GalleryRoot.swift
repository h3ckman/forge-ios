// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// The Gallery's shell, the same shape as Thingforge's: Browse, Scenes, Foundations and Rules,
/// with Search in its own circle; a sidebar on iPad that lists Browse's groups; a bar that
/// minimizes as you scroll; and the Tune bar in the tab bar's bottom accessory.
struct GalleryRoot: View {
    enum Destination: Hashable {
        case browse, scenes, foundations, rules, search
        case group(EntryGroup)
    }

    @Environment(GallerySettings.self) private var settings
    @Environment(GalleryLibrary.self) private var library
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selection = Destination.browse
    @State private var showsEnvironment = false
    @State private var showsSettings = false
    @State private var whatsNew: PendingWhatsNew?
    @State private var router = GalleryRouter()
    @State private var search = SearchState()
    @State private var pageControls = PageControls()
    @State private var tipShowing = false
    private let environmentTip = EnvironmentTip()

    init() {
        // Before the first body, so a launch that hides the Gallery's tips never shows one.
        GalleryTips.hiddenAtLaunch = GalleryLaunch.current.hidesGalleryTips
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("Browse", systemImage: "square.grid.2x2", value: Destination.browse) {
                BrowseView()
            }
            // The groups are a sidebar's shortcut on iPad; a phone's bar keeps the five tabs.
            TabSection("Groups") {
                ForEach(EntryGroup.allCases) { group in
                    Tab(value: Destination.group(group)) {
                        NavigationStack {
                            GroupPage(group: group)
                                .galleryDestinations()
                        }
                    } label: {
                        Label { Text(group.name) } icon: { Image(systemName: group.systemImage) }
                    }
                    .tabPlacement(.sidebarOnly)
                }
            }
            .hidden(sizeClass != .regular)
            Tab("Scenes", systemImage: "theatermasks", value: Destination.scenes) {
                ScenesView()
            }
            Tab("Foundations", systemImage: "paintpalette", value: Destination.foundations) {
                FoundationsView()
            }
            Tab("Rules", systemImage: "list.number", value: Destination.rules) {
                RulesView()
            }
            Tab(value: Destination.search, role: .search) {
                SearchView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabViewSidebarBottomBar {
            Button("Settings", systemImage: "gearshape") { showsSettings = true }
                .accessibilityIdentifier("sidebar.settings")
        }
        .searchable(text: $search.text, tokens: $search.tokens, prompt: Text("Entries, rules, group:, rule:7")) { token in
            Label { Text(verbatim: token.text) } icon: { Image(systemName: token.kind.systemImage) }
        }
        .searchTabInOwnCircle()
        .minimizesTabBarOnScroll()
        .statusAccessory {
            Button {
                environmentTip.invalidate(reason: .actionPerformed)
                showsEnvironment = true
            } label: {
                // The outline while every switch matches the device, the fill while one differs, so the
                // symbol itself says so when Reduce Motion stops its breathing.
                AccessoryStatus(systemImage: settings.isDevice ? "wrench.adjustable" : EnvironmentSheet.systemImage,
                                title: Text(EnvironmentSheet.title),
                                detail: Text(verbatim: settings.summary),
                                inlineDetail: Text(verbatim: settings.textSize?.shortName ?? String(localized: settings.appearance.name)),
                                attention: AccessoryStatus.Attention(change: settings.summary.hashValue, ongoing: !settings.isDevice,
                                                                     pointing: tipShowing))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(GalleryID.environmentBar)
            .accessibilityLabel(Text("\(EnvironmentSheet.title): \(settings.summary)"))
            .popoverTip(environmentTip, arrowEdge: .bottom)
            .task {
                for await status in environmentTip.statusUpdates {
                    if case .available = status { tipShowing = true } else { tipShowing = false }
                }
            }
        }
        .sheet(isPresented: $showsEnvironment) {
            EnvironmentSheet(showsStageWidth: sizeClass == .regular)
        }
        .sheet(isPresented: $showsSettings) {
            SettingsView()
                .environment(\.windowSizeClass, sizeClass)
        }
        .developerOverlays()
        .sheet(item: $whatsNew) { pending in
            WhatsNewInGallery(entries: pending.entries) { entry in
                whatsNew = nil
                router.open(entry, in: &selection)
            } done: {
                whatsNew = nil
            }
            .interactiveDismissDisabled()
        }
        .environment(router)
        .environment(pageControls)
        .environment(\.showSettings, ShowSettingsAction { showsSettings = true })
        .environment(search)
        .onChange(of: sizeClass, initial: true) { _, sizeClass in
            // A compact window has no group tabs: show the open group on Browse instead.
            if sizeClass != .regular, case .group(let group) = selection {
                selection = .browse
                router.browsePath.append(GroupRoute(group: group))
            }
        }
        .onChange(of: router.whatsNewRequests) { whatsNew = PendingWhatsNew(WhatsNewInGallery.latest(since: nil)) }
        .onAppear {
            let launch = GalleryLaunch.current
            if let name = launch.listEntries {
                do {
                    try RegistryListing().write(named: name)
                    exit(0)
                } catch {
                    print("Gallery: couldn't write the registry listing \(name): \(error)")
                    exit(1)
                }
            }
            let entry = launch.entry.flatMap(Registry.entry)
            let scene = launch.scene.flatMap(Registry.entry).flatMap { $0.layer == .scene ? $0 : nil }
            if entry != nil || scene != nil {
                if let entry {
                    router.open(entry, opening: launch.entryOpening, in: &selection)
                } else {
                    selection = .scenes
                }
                library.markOpened()
                EnvironmentTip.whatsNewClosed = true
                return
            }
            whatsNew = PendingWhatsNew(WhatsNewInGallery.entries(since: library.lastOpened))
            library.markOpened()
            if whatsNew == nil { EnvironmentTip.whatsNewClosed = true }
        }
        .onChange(of: whatsNew == nil) { _, closed in
            if closed { EnvironmentTip.whatsNewClosed = true }
        }
    }
}

/// The entries What's New shows; there is none when nothing is new.
private struct PendingWhatsNew: Identifiable {
    let entries: [GalleryEntry]
    var id: [String] { entries.map(\.id) }

    init?(_ entries: [GalleryEntry]) {
        guard !entries.isEmpty else { return nil }
        self.entries = entries
    }
}

/// Opens entries from anywhere: What's New, Search and the rules' entry lists.
@Observable @MainActor final class GalleryRouter {
    var browsePath = NavigationPath()
    var searchPath = NavigationPath()
    /// Counts requests to show What's New again (Browse's View menu).
    var whatsNewRequests = 0

    /// Shows `entry`'s page on the Browse tab, opened as `opening` asks.
    func open(_ entry: GalleryEntry, opening: EntryOpening = EntryOpening(), in selection: inout GalleryRoot.Destination) {
        selection = .browse
        browsePath.append(EntryRoute(id: entry.id, opening: opening))
    }
}

extension EnvironmentValues {
    /// Shows the Gallery's Settings (the gear in Browse's toolbar).
    @Entry var showSettings: ShowSettingsAction = ShowSettingsAction {}
}

/// Shows Settings; equatable so the environment doesn't redraw for a new closure.
struct ShowSettingsAction: Equatable {
    let action: @MainActor () -> Void
    init(_ action: @escaping @MainActor () -> Void) { self.action = action }
    @MainActor func callAsFunction() { action() }
    static func == (a: Self, b: Self) -> Bool { true }
}

/// A navigation value for an entry's page.
struct EntryRoute: Hashable {
    let id: String
    /// The variant, state and backdrop it opens on; the defaults unless a launch flag asks.
    var opening = EntryOpening()
}

/// A navigation value for a group's See All page.
struct GroupRoute: Hashable {
    let group: EntryGroup
}

extension View {
    /// The pages every Gallery stack can push: entries and groups.
    func galleryDestinations() -> some View {
        navigationDestination(for: EntryRoute.self) { route in
            if let entry = Registry.entry(route.id) { EntryPage(entry: entry, opening: route.opening) }
        }
        .navigationDestination(for: GroupRoute.self) { route in
            GroupPage(group: route.group)
        }
    }

    /// Keeps the Tune bar to the Gallery's own tab bar. A tab bar's bottom accessory reaches
    /// every `TabView` below it, presentations included, so an entry with a tab bar of its own
    /// would show the Tune bar over its bottom strip. Apply it where an entry runs live; an
    /// entry's own accessory still shows, since its `TabView` sets it nearer.
    func withoutGalleryAccessory() -> some View {
        statusAccessory(isEnabled: false) { EmptyView() }
    }
}

/// The first tip: it points at the Tune bar once What's New has closed.
struct EnvironmentTip: Tip {
    @Parameter static var whatsNewClosed: Bool = false

    var title: Text { Text("Try the switches") }
    var message: Text? { Text("\(EnvironmentSheet.title) appearance, theme, text size and more here, for every page, with the page's own switches on top.") }
    var image: Image? { Image(systemName: EnvironmentSheet.systemImage) }
    var rules: [Rule] {
        #Rule(Self.$whatsNewClosed) { $0 }
        #Rule(GalleryTips.$hiddenAtLaunch) { !$0 }
    }
}
