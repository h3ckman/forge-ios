// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Diagnostics
import SwiftUI
import ForgeUI
import ModelViewer
import PrinterKit
import ProjectStore

/// The top level (forge-ios docs/app/navigation.md, D-33): Discover · Create · Library · Printer,
/// with Search in its own circle at the bar's trailing end. A floating tab bar on iPhone that
/// shrinks as a page scrolls; on iPad the top tab bar, and the sidebar with Library's sections,
/// its folders and the saved printers. Settings opens from a toolbar button on every tab and the
/// bottom of the sidebar. The current-print bar sits above the tab bar while the selected printer
/// prints, and moves inline beside it once the bar shrinks.
///
/// With the rebuilt screens, the window keeps its tab between launches (SWIFTUI-8), `forge://`
/// links open every page (`AppLink`), and demo mode says it's on in the tab bar's accessory.
/// The stores come in once, as `AppStores`.
struct RootView: View {
    enum Section: Hashable {
        case discover, create, projects, printer, search
        /// The sidebar's Plates row under Create: the kept plates (rebuilt screens only).
        case createPlates
        /// A sidebar row under Library: one of its sections or folders.
        case library(LibraryFilter)
        /// A sidebar row under Printer: one saved printer.
        case savedPrinter(UUID)

        /// Printer, from the tab bar or a printer's sidebar row.
        var isPrinter: Bool {
            switch self {
            case .printer, .savedPrinter: true
            default: false
            }
        }

        /// Library, from the tab bar or one of its sidebar rows.
        var isLibrary: Bool {
            switch self {
            case .projects, .library: true
            default: false
            }
        }
    }
    @Environment(AppRouter.self) private var router
    @Environment(PrinterStore.self) private var printer
    let stores: AppStores
    let library: PrinterLibrary
    /// Library's folders for the sidebar; `nil` for every folder Library reads.
    let folders: [SidebarFolder]?
    @State private var showingSettings = false
    @State private var settingsAskedForWelcome = false
    @State private var showingWelcome = false
    @State private var workspace: WorkspaceSession?
    /// Where a plate's cover zooms from: the view that opened it, named by `WorkspaceSession.zoomSource`.
    @Namespace private var plateZoom
    @State private var printBar = PrintBarRequests()
    /// What keeps the sidebar's rows out of the top tab bar (`defaultVisibility` needs it);
    /// nothing is customisable.
    @State private var customization = TabViewCustomization()
    @Environment(\.aiServices) private var ai
    @AppStorage(TipsSetting.key) private var showsTips = true
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false
    /// The rebuilt Search's text: its field sits on the search tab at compact width.
    @State private var searchText = ""
    /// Whether the rebuilt Search's field is active; it ends when another tab is chosen.
    @State private var searchPresented = false
    /// `false` in previews and tests, which don't want the first-launch welcome.
    let showsWelcome: Bool
    /// The selected tab, kept for the window (rebuilt screens only): `Section.storageKey`.
    @SceneStorage("shell.tab") private var storedTab = ""
    @State private var restoredTab = false
    /// Discover's stack, which a `forge://model` link pushes onto (rebuilt screens only).
    @State private var discoverPath = NavigationPath()
    @State private var showsModelLinkError = false
    /// The page Settings opens at, from a `forge://settings` link.
    @State private var settingsStart: SettingsRoute?
    /// Create's draft in demo mode, with the rebuilt screens: a sample for Continue.
    @State private var demoDraft: CreateFlow?
    @State private var sharedMessages: [String] = []
    @State private var showingSharedMessages = false
    @Environment(\.scenePhase) private var scenePhase
    /// The sidebar's extra rows exist only where there's a sidebar (regular width and height):
    /// a bottom tab bar ignores `defaultVisibility` and would show them as tabs of their own,
    /// iPhone landscape included.
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var hasSidebar: Bool { sizeClass == .regular && verticalSizeClass == .regular }
    @Environment(ProblemReports.self) private var problems

    /// - Parameters:
    ///   - stores: the app's stores; `ForgeApp` passes them once.
    ///   - library: the saved printers; `stores.printers` when nil.
    ///   - folders: Library's folders for the sidebar; every folder Library reads when nil.
    init(stores: AppStores = .live, library: PrinterLibrary? = nil, folders: [SidebarFolder]? = nil, showsWelcome: Bool = true) {
        self.stores = stores
        self.library = library ?? stores.printers
        self.folders = folders
        self.showsWelcome = showsWelcome
    }

    var body: some View {
        @Bindable var router = router
        @Bindable var problems = problems
        TabView(selection: $router.tab) {
            Tab("Discover", systemImage: "sparkles", value: .discover) {
                TabRoot(title: "Discover", showingSettings: $showingSettings, path: rebuilt ? $discoverPath : nil) {
                    if rebuilt {
                        DiscoverHomeView(model: stores.discover, sites: stores.sites, sourcesRequest: stores.sourcesRequest, projects: stores.projects)
                    } else {
                        DiscoverView()
                    }
                }
            }
            .customizationID("discover")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            Tab("Create", systemImage: "plus.square.on.square", value: .create) {
                if rebuilt {
                    if let demoDraft {
                        CreateHomeView(keptPlates: stores.keptPlates, showingSettings: $showingSettings, flow: demoDraft)
                    } else {
                        CreateHomeView(keptPlates: stores.keptPlates, showingSettings: $showingSettings)
                    }
                } else {
                    TabRoot(title: "Create", showingSettings: $showingSettings) { CreateView() }
                }
            }
            .customizationID("create")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            if hasSidebar, rebuilt {
                TabSection {
                    Tab(value: Section.createPlates) {
                        TabRoot(title: "Plates", showingSettings: $showingSettings) { CreatePlatesListView(keptPlates: stores.keptPlates) }
                    } label: {
                        Label {
                            Text("Plates", tableName: "Shared", comment: "The iPad sidebar: Create's plates in progress")
                        } icon: {
                            Image(systemName: "square.dashed")
                        }
                    }
                    .customizationID("create.plates")
                    .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                } header: {
                    Text("Create", tableName: "Shared", comment: "The iPad sidebar: the section under Create")
                }
                .customizationID("create.sections")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            }
            Tab("Library", systemImage: "books.vertical", value: .projects) {
                if rebuilt {
                    LibraryView(keptPlates: stores.keptPlates, discover: stores.discover, sites: stores.sites, printers: library,
                                showingSettings: $showingSettings)
                } else {
                    LibraryStack(showingSettings: $showingSettings)
                }
            }
            .customizationID("library")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            if hasSidebar {
                TabSection {
                    ForEach(SidebarLibraryRow.allCases) { row in
                        Tab(value: Section.library(row.filter)) {
                            if rebuilt {
                                LibraryView(keptPlates: stores.keptPlates, discover: stores.discover, sites: stores.sites, printers: library,
                                            filter: row.filter, showingSettings: $showingSettings)
                            } else {
                                LibraryStack(filter: row.filter, showingSettings: $showingSettings)
                            }
                        } label: {
                            if rebuilt, let scope = LibraryScope(row.filter) {
                                SidebarLibraryKindLabelView(scope: scope)
                            } else {
                                Label { Text(row.title) } icon: { Image(systemName: row.systemImage) }
                            }
                        }
                        .customizationID("library.\(row)")
                        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                    }
                } header: {
                    rebuilt ? Text("Library", tableName: "Shared", comment: "The iPad sidebar: Library's kinds") : Text("Library")
                }
                .customizationID("library.sections")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                TabSection {
                    ForEach(sidebarFolders) { folder in
                        Tab(value: Section.library(.folder(folder.id))) {
                            if rebuilt {
                                LibraryView(keptPlates: stores.keptPlates, discover: stores.discover, sites: stores.sites, printers: library,
                                            filter: .folder(folder.id), showingSettings: $showingSettings)
                            } else {
                                LibraryStack(filter: .folder(folder.id), showingSettings: $showingSettings)
                            }
                        } label: {
                            if rebuilt {
                                SidebarLocationRowView(folder: folder)
                            } else {
                                SidebarFolderLabel(folder: folder)
                            }
                        }
                        .customizationID("library.folder.\(folder.id)")
                        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                    }
                } header: {
                    rebuilt ? Text("Locations", tableName: "Shared", comment: "The iPad sidebar: Library's folders, as Files calls them")
                        : Text("Locations")
                }
                .customizationID("library.folders")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            }
            Tab("Printer", systemImage: "printer", value: .printer) {
                TabRoot(title: "Printer", showingSettings: $showingSettings) {
                    if rebuilt { PrinterDashboardView(library: library) } else { PrinterView() }
                }
            }
            .customizationID("printer")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            if hasSidebar {
                TabSection {
                    ForEach(library.records) { record in
                        Tab(value: Section.savedPrinter(record.id)) {
                            TabRoot(title: "Printer", showingSettings: $showingSettings) {
                                if rebuilt { PrinterDashboardView(library: library) } else { PrinterView() }
                            }
                        } label: {
                            if rebuilt {
                                SidebarPrinterRowView(record: record, store: printer, isSelected: record.id == library.selected?.id)
                            } else {
                                SidebarPrinterLabel(record: record, store: printer, isSelected: record.id == library.selected?.id)
                            }
                        }
                        .customizationID("printer.\(record.id)")
                        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                    }
                } header: {
                    rebuilt ? Text("Printers", tableName: "Shared", comment: "The iPad sidebar: the saved printers") : Text("Printers")
                }
                .customizationID("printers")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            }
            Tab(value: .search, role: .search) {
                TabRoot(title: "Search", showingSettings: $showingSettings) {
                    if rebuilt {
                        SearchPageView(text: $searchText, model: stores.discover, router: router, sites: stores.sites,
                                       sourcesRequest: stores.sourcesRequest, projects: stores.projects, printers: library)
                    } else {
                        SearchView()
                    }
                }
                // The rebuilt Search's field at compact width, on the search tab's own content:
                // on the tab view it went to whichever tab was selected. At regular width the
                // page carries it.
                .modifier(AppSearchField(place: .tabView, isEnabled: rebuilt, text: $searchText, isPresented: $searchPresented,
                                         prompt: Text("Models, Library, Printer and Help", tableName: "Search",
                                                      comment: "Search's field: what it searches")))
            }
            .customizationID("search")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabViewCustomization($customization)
        .searchTabInOwnCircle()
        .minimizesTabBarOnScroll()
        .defaultAdaptableTabBarPlacement(router.tab.isLibrary ? .sidebar : .tabBar)
        .tabViewSidebarBottomBar {
            Button("Settings", systemImage: "gearshape") { showingSettings = true }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
        }
        .statusAccessory(isEnabled: showsPrintBar || showsDemoLabel) {
            if rebuilt {
                ShellAccessoryView(store: printer, record: library.selected, showsPrint: showsPrintBar,
                                   demo: showsDemoLabel ? stores.demo : nil) { router.tab = .printer }
            } else {
                PrintAccessory(store: printer) { router.tab = .printer }
            }
        }
        .environment(\.printBarRequests, printBar)
        .onChange(of: router.tab) { _, tab in
            follow(tab)
            if tab != .search { searchPresented = false }
            if rebuilt { storedTab = tab.storageKey }
        }
        .onAppear(perform: restoreTab)
        .onChange(of: router.modelLink, initial: true) { _, id in
            guard let id else { return }
            router.modelLink = nil
            Task { await openModel(id) }
        }
        .alert(Text("Couldn't Open the Model", tableName: "Shared", comment: "A forge://model link: the model couldn't be fetched"),
               isPresented: $showsModelLinkError) {
            Button(role: .cancel) {} label: { Text("OK", tableName: "Shared", comment: "Closes an alert") }
        } message: {
            Text("Its site didn't answer. Check your connection, or find it in Discover.", tableName: "Shared",
                 comment: "A forge://model link: why the model page didn't open")
        }
        .onChange(of: router.settingsLink, initial: true) { _, link in
            guard let link else { return }
            router.settingsLink = nil
            settingsStart = link.page
            showingSettings = true
        }
        .onChange(of: showsDemoDraft, initial: true) { _, shows in
            demoDraft = shows ? CreateFlow(session: DemoContent.draft()) : nil
        }
        .onChange(of: hasSidebar) { _, sidebar in
            // The sidebar's rows go away with the sidebar; keep the tab they belong to.
            guard !sidebar else { return }
            if case .library = router.tab { router.tab = .projects }
            if case .savedPrinter = router.tab { router.tab = .printer }
            if router.tab == .createPlates { router.tab = .create }
        }
        // The rebuilt Settings asks for the welcome by closing; it opens once Settings has gone (UI-15).
        .sheet(isPresented: $showingSettings, onDismiss: {
            settingsStart = nil
            if settingsAskedForWelcome {
                settingsAskedForWelcome = false
                showingWelcome = true
            }
        }) {
            if rebuilt {
                AppSettingsView(library: library, sites: stores.sites, startingRoute: settingsStart) {
                    settingsAskedForWelcome = true
                    showingSettings = false
                }
                .id(settingsStart)
            } else {
                SettingsView()
            }
        }
        .welcomeScreenSheet(isPresented: $showingWelcome, isRevisit: true)
        .fullScreenCover(item: $workspace) { session in
            if rebuilt {
                PlateEditorView(session: session, keptPlates: stores.keptPlates, libraryFolder: stores.projects.saveLocation.url)
            } else {
                WorkspaceView(model: session.model)
            }
        }
        .fullScreenCover(item: $router.gcodeFile) { file in
            if rebuilt { GCodeViewerView(file: file, printers: library) } else { GCodeFileView(file: file) }
        }
        .environment(\.openWorkspace, OpenWorkspaceAction { workspace = $0 })
        .environment(\.plateZoom, plateZoom)
        // The selected printer stays connected whichever tab shows, so notifications and the
        // Live Activity follow the print.
        .task(id: PrinterStore.Target(library.selected)) {
            printer.connect(to: library.selected)
            problems.update { $0.connector = ReportContextTags.connector(library.selected?.connection.connector ?? .export) }
            #if DEBUG
            DoctorPreviewLaunch.apply(to: printer)
            #endif
        }
        // What a problem report says the app was doing (forge D-60): the screen, not its content.
        .onChange(of: router.tab, initial: true) { _, tab in
            if workspace == nil, !showingSettings { problems.showing(ReportContextTags.screen(tab)) }
        }
        .onChange(of: showingSettings) { _, shown in
            problems.showing(shown ? ReportContextTags.settings : ReportContextTags.screen(router.tab))
        }
        .onChange(of: workspace == nil) { _, closed in
            if closed { problems.showing(ReportContextTags.screen(router.tab)) }
        }
        .sheet(item: $problems.offer) { if rebuilt { ProblemReportOfferView(report: $0) } else { ProblemReportOfferSheet(report: $0) } }
        // On a background, so the switch changes which note shows without rebuilding the tabs.
        .background {
            if rebuilt {
                Color.clear.modifier(FirstSaveNoteSheetPresenter(store: stores.projects))
            } else {
                Color.clear.firstSaveNote()
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            sharedMessages = await SharedImports.fileWaiting()
            showingSharedMessages = !sharedMessages.isEmpty
        }
        .alert("From the share sheet", isPresented: $showingSharedMessages, presenting: sharedMessages) { _ in
            Button("Show in Library") { router.tab = .projects }
            Button("OK", role: .cancel) {}
        } message: { messages in
            Text(messages.joined(separator: "\n"))
        }
        .onChange(of: router.sliceFile) { _, file in
            guard let file else { return }
            router.sliceFile = nil
            let model = WorkspaceModel(title: file.deletingPathExtension().lastPathComponent, printer: library.selected)
            workspace = WorkspaceSession(model: model)
            Task { await model.importFiles([file]) }
        }
        .welcomeOnFirstLaunch(enabled: showsWelcome && !rebuilt)
        .welcomeScreenOnLaunch(enabled: showsWelcome && rebuilt)
        .helpSheet()
        .task(id: settingsState) {
            TourPrinterTip.update(printers: library)
            DiscoverSignInTip.update()
            problems.update { context in
                for choice in AIProviderChoice.allCases { context.setSwitch(ReportContextTags.ai(choice), choice == ai?.choice) }
                context.setSwitch(ReportContextTags.tips, showsTips)
                context.setSwitch(ReportContextTags.wgpuPlate, PlateRenderer.current() == .wgpu)
                context.demoMode = stores.demo.isOn
            }
        }
    }

    private var sidebarFolders: [SidebarFolder] { folders ?? SidebarFolder.current(in: stores.projects) }

    /// Demo mode's label in the tab bar's accessory: with the rebuilt screens, unless demo mode
    /// came from the launch argument (UI tests and the store screenshots), so App Store
    /// pictures never show it.
    private var showsDemoLabel: Bool { rebuilt && stores.demo.isOn && !stores.demo.fromLaunchArgument }

    private var showsDemoDraft: Bool { rebuilt && stores.demo.isOn }

    /// Shows the tab this window had last time, once, unless something (a link) already chose one.
    private func restoreTab() {
        guard !restoredTab else { return }
        restoredTab = true
        guard rebuilt, router.tab == .discover, let kept = Section(storageKey: storedTab) else { return }
        router.tab = kept.restored(hasSidebar: hasSidebar, printers: library.records.map(\.id), folders: sidebarFolders.map(\.id))
    }

    /// A `forge://model` link: the model's page on Discover, once its site answers.
    private func openModel(_ id: CatalogItem.ID) async {
        do {
            let item = try await stores.discover.catalog.item(id)
            discoverPath = NavigationPath([CatalogRoute.item(item)])
        } catch {
            showsModelLinkError = true
        }
    }

    private var showsPrintBar: Bool {
        PrintBarVisibility.isShown(hasJob: printer.hasJob, tab: router.tab, hiddenByScreen: printBar.isHidden)
    }

    /// A saved printer's sidebar row selects it. (Library's rows each show their own kind or folder.)
    private func follow(_ tab: Section) {
        switch tab {
        case .savedPrinter(let id): if library.selected?.id != id { library.select(id) }
        default: break
        }
    }

    /// What the tips' rules and problem reports mirror; any change updates them.
    private var settingsState: [String] {
        [ai.map { "\($0.choice.rawValue) \($0.onDevice?.isAvailable == true) \($0.localStore.state == .ready)" } ?? "",
         library.selected?.id.uuidString ?? "", stores.projects.usesChosenFolder.description,
         showsTips.description, stores.demo.isOn.description,
         PlateRenderer.current().rawValue]
    }
}

/// Each tab's root: its own navigation stack and the Settings button.
private struct TabRoot<Content: View>: View {
    let title: LocalizedStringResource
    @Binding var showingSettings: Bool
    /// The stack's path, for a tab a link pushes onto; nil leaves the stack its own.
    var path: Binding<NavigationPath>?
    @ViewBuilder var content: Content

    var body: some View {
        if let path {
            NavigationStack(path: path) { page }
        } else {
            NavigationStack { page }
        }
    }

    private var page: some View {
        content
            .navigationTitle(Text(title))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
            }
    }
}

/// Library's kinds in the iPad sidebar (mockups round 3, 2.7), each everything of that kind.
enum SidebarLibraryRow: CaseIterable, Identifiable {
    case models, prints, captures

    var id: Self { self }

    var filter: LibraryFilter {
        switch self {
        case .models: .models
        case .prints: .prints
        case .captures: .captures
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .models: "Models"
        case .prints: "Prints"
        case .captures: "Captures"
        }
    }

    var systemImage: String {
        switch self {
        case .models: "cube"
        case .prints: "printer.filled.and.paper"
        case .captures: "camera.viewfinder"
        }
    }
}

/// One of Library's folders as the sidebar lists it.
struct SidebarFolder: Identifiable, Hashable {
    let id: LibraryFolderID
    let name: String
    /// New projects save here.
    let isSaveLocation: Bool

    /// Every folder `projects` reads, the save location marked.
    @MainActor static func current(in projects: ProjectsStore) -> [SidebarFolder] {
        projects.folders.map { SidebarFolder(id: $0.id, name: $0.name, isSaveLocation: $0.isSaveLocation) }
    }

    /// The app's own folder's identity.
    static let appFolderID = LibraryFolder.appFolderID
}

private struct SidebarFolderLabel: View {
    let folder: SidebarFolder

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 0) {
                Text(folder.name)
                if folder.isSaveLocation {
                    Text("saving here").font(.caption).foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "folder")
        }
    }
}

/// A saved printer in the sidebar, with where its print stands when it's the one connected.
private struct SidebarPrinterLabel: View {
    let record: PrinterRecord
    let store: PrinterStore
    let isSelected: Bool

    var body: some View {
        Label {
            HStack {
                Text(record.name)
                Spacer()
                if isSelected, store.hasJob {
                    Text(PrintAccessoryText.detail(progress: store.progress, timeLeft: nil, paused: store.isPaused))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "printer")
        }
    }
}
