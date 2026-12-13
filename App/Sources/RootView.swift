// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI
import ForgeUI
import ModelViewer
import PrinterKit

/// The top level (forge-ios docs/app-structure.md, D-33): Discover · Create · Library · Printer
/// · Search, five ordinary tabs. A floating tab bar on iPhone; on iPad the top tab bar, and the
/// sidebar with Library's sections, its folders and the saved printers. Settings opens from a
/// toolbar button on every tab and the bottom of the sidebar. The current-print bar sits above
/// the tab bar while the selected printer prints.
struct RootView: View {
    enum Section: Hashable {
        case discover, create, projects, printer, search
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
    @State private var router = AppRouter.shared
    @Environment(PrinterStore.self) private var printer
    var library: PrinterLibrary = .shared
    /// Library's folders for the sidebar.
    var folders: [SidebarFolder] = SidebarFolder.current
    @State private var showingSettings = false
    @State private var workspace: WorkspaceSession?
    @State private var printBar = PrintBarRequests()
    /// What keeps the sidebar's rows out of the top tab bar (`defaultVisibility` needs it);
    /// nothing is customisable.
    @State private var customization = TabViewCustomization()
    @Environment(\.appGuides) private var guides
    @Environment(\.aiServices) private var ai
    /// `false` in previews and tests, which don't want the first-launch welcome.
    var showsWelcome = true
    @State private var sharedMessages: [String] = []
    @Environment(\.scenePhase) private var scenePhase
    /// The sidebar's extra rows exist only where there's a sidebar (regular width and height):
    /// a bottom tab bar ignores `defaultVisibility` and would show them as tabs of their own,
    /// iPhone landscape included.
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var hasSidebar: Bool { sizeClass == .regular && verticalSizeClass == .regular }
    @State private var problems = ProblemReports.shared

    var body: some View {
        TabView(selection: $router.tab) {
            Tab("Discover", systemImage: "sparkles", value: .discover) {
                TabRoot(title: "Discover", showingSettings: $showingSettings) { DiscoverView() }
            }
            .customizationID("discover")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            Tab("Create", systemImage: "plus.square.on.square", value: .create) {
                TabRoot(title: "Create", showingSettings: $showingSettings) { CreateView() }
            }
            .customizationID("create")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            Tab("Library", systemImage: "books.vertical", value: .projects) {
                TabRoot(title: "Library", showingSettings: $showingSettings) { ProjectsView() }
            }
            .customizationID("library")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            if hasSidebar {
                TabSection("Library") {
                    ForEach(SidebarLibraryRow.allCases) { row in
                        Tab(row.title, systemImage: row.systemImage, value: Section.library(row.filter)) {
                            TabRoot(title: "Library", showingSettings: $showingSettings) { ProjectsView() }
                        }
                        .customizationID("library.\(row)")
                        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                    }
                }
                .customizationID("library.sections")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                TabSection("Folders") {
                    ForEach(folders) { folder in
                        Tab(value: Section.library(.folder(folder.id))) {
                            TabRoot(title: "Library", showingSettings: $showingSettings) { ProjectsView() }
                        } label: {
                            SidebarFolderLabel(folder: folder)
                        }
                        .customizationID("library.folder.\(folder.id)")
                        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                    }
                }
                .customizationID("library.folders")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            }
            Tab("Printer", systemImage: "printer", value: .printer) {
                TabRoot(title: "Printer", showingSettings: $showingSettings) { PrinterView() }
            }
            .customizationID("printer")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            if hasSidebar {
                TabSection("Printers") {
                    ForEach(library.records) { record in
                        Tab(value: Section.savedPrinter(record.id)) {
                            TabRoot(title: "Printer", showingSettings: $showingSettings) { PrinterView() }
                        } label: {
                            SidebarPrinterLabel(record: record, store: printer, isSelected: record.id == library.selected?.id)
                        }
                        .customizationID("printer.\(record.id)")
                        .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                    }
                }
                .customizationID("printers")
                .defaultVisibility(.hidden, for: .tabBar)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
            }
            Tab("Search", systemImage: "magnifyingglass", value: .search) {
                TabRoot(title: "Search", showingSettings: $showingSettings) { SearchView() }
            }
            .customizationID("search")
            .customizationBehavior(.disabled, for: .sidebar, .tabBar)
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabViewCustomization($customization)
        .defaultAdaptableTabBarPlacement(router.tab.isLibrary ? .sidebar : .tabBar)
        .tabViewSidebarBottomBar {
            Button("Settings", systemImage: "gearshape") { showingSettings = true }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.vertical, 8)
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: showsPrintBar) {
            PrintAccessory(store: printer) { router.tab = .printer }
        }
        .environment(\.printBarRequests, printBar)
        .onChange(of: router.tab) { _, tab in follow(tab) }
        .onChange(of: hasSidebar) { _, sidebar in
            // The sidebar's rows go away with the sidebar; keep the tab they belong to.
            guard !sidebar else { return }
            if case .library = router.tab { router.tab = .projects }
            if case .savedPrinter = router.tab { router.tab = .printer }
        }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .fullScreenCover(item: $workspace) { session in
            WorkspaceView(model: session.model)
        }
        .fullScreenCover(item: $router.gcodeFile) { GCodeFileView(file: $0) }
        .environment(\.openWorkspace, OpenWorkspaceAction { workspace = $0 })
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
        .sheet(item: $problems.offer) { ProblemReportOfferSheet(report: $0) }
        .firstSaveNote()
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            sharedMessages = await SharedImports.fileWaiting()
        }
        .alert("From the share sheet", isPresented: Binding(get: { !sharedMessages.isEmpty }, set: { if !$0 { sharedMessages = [] } })) {
            Button("Show in Library") { router.tab = .projects }
            Button("OK", role: .cancel) {}
        } message: {
            Text(sharedMessages.joined(separator: "\n"))
        }
        .onChange(of: router.sliceFile) { _, file in
            guard let file else { return }
            router.sliceFile = nil
            let model = WorkspaceModel(title: file.deletingPathExtension().lastPathComponent, printer: library.selected)
            workspace = WorkspaceSession(model: model)
            Task { await model.importFiles([file]) }
        }
        .welcomeOnFirstLaunch(guides, enabled: showsWelcome)
        .task(id: settingsState) {
            if let guides { ForgeGuides.update(guides, ai: ai) }
            problems.update { context in
                for choice in AIProviderChoice.allCases { context.setSwitch(ReportContextTags.ai(choice), choice == ai?.choice) }
                context.setSwitch(ReportContextTags.tips, guides?.showsTips ?? false)
                context.setSwitch(ReportContextTags.wgpuPlate, UserDefaults.standard.string(forKey: PlateRenderer.defaultsKey) == PlateRenderer.wgpu.rawValue)
                context.demoMode = DemoMode.shared.isOn
            }
        }
    }

    private var showsPrintBar: Bool {
        PrintBarVisibility.isShown(hasJob: printer.hasJob, tab: router.tab, hiddenByScreen: printBar.isHidden)
    }

    /// A sidebar row asks Library for its section or folder, or selects a saved printer.
    private func follow(_ tab: Section) {
        switch tab {
        case .library(let filter): router.libraryFilter = filter
        case .savedPrinter(let id): if library.selected?.id != id { library.select(id) }
        default: break
        }
    }

    /// What the guides' facts mirror; any change updates them.
    private var settingsState: [String] {
        [ai.map { "\($0.choice.rawValue) \($0.onDevice?.isAvailable == true) \($0.localStore.state == .ready)" } ?? "",
         PrinterLibrary.shared.selected?.id.uuidString ?? "", ProjectsStore.shared.usesChosenFolder.description,
         guides?.showsTips.description ?? "", DemoMode.shared.isOn.description,
         UserDefaults.standard.string(forKey: PlateRenderer.defaultsKey) ?? ""]
    }
}

/// Each tab's root: its own navigation stack and the Settings button.
private struct TabRoot<Content: View>: View {
    let title: String
    @Binding var showingSettings: Bool
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") { showingSettings = true }
                    }
                }
        }
    }
}

/// Library's sections in the iPad sidebar (mockups round 3, 2.7).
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

    /// The folders Library reads today: the one location `ProjectsStore` has.
    @MainActor static var current: [SidebarFolder] {
        [SidebarFolder(id: appFolderID, name: ProjectsStore.shared.locationName, isSaveLocation: true)]
    }

    /// The identity of today's single location.
    static let appFolderID = LibraryFolderID(uuidString: "5F0D7E52-3A1B-4C8E-9C1D-6B2A4E7F9A10")!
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
