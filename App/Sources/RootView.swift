// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ModelViewer

/// The top level (forge-ios docs/app-structure.md, D-33): Discover · Create · Projects · Printer,
/// plus Search. A tab bar when compact, a sidebar otherwise. Settings opens from a toolbar button.
struct RootView: View {
    enum Section: Hashable { case discover, create, projects, printer, search }
    @State private var router = AppRouter.shared
    @Environment(PrinterStore.self) private var printer
    private var library: PrinterLibrary { .shared }
    @State private var showingSettings = false
    @State private var workspace: WorkspaceSession?
    @Environment(\.appGuides) private var guides
    @Environment(\.aiServices) private var ai
    /// `false` in previews and tests, which don't want the first-launch welcome.
    var showsWelcome = true
    @State private var sharedMessages: [String] = []
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $router.tab) {
            Tab("Discover", systemImage: "sparkles", value: .discover) {
                TabRoot(title: "Discover", showingSettings: $showingSettings) { DiscoverView() }
            }
            Tab("Create", systemImage: "plus.square.on.square", value: .create) {
                TabRoot(title: "Create", showingSettings: $showingSettings) { CreateView() }
            }
            Tab("Projects", systemImage: "folder", value: .projects) {
                TabRoot(title: "Projects", showingSettings: $showingSettings) { ProjectsView() }
            }
            Tab("Printer", systemImage: "printer", value: .printer) {
                TabRoot(title: "Printer", showingSettings: $showingSettings) { PrinterView() }
            }
            Tab(value: .search, role: .search) {
                TabRoot(title: "Search", showingSettings: $showingSettings) { SearchView() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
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
            #if DEBUG
            DoctorPreviewLaunch.apply(to: printer)
            #endif
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            sharedMessages = await SharedImports.fileWaiting()
        }
        .alert("From the share sheet", isPresented: Binding(get: { !sharedMessages.isEmpty }, set: { if !$0 { sharedMessages = [] } })) {
            Button("Show Projects") { router.tab = .projects }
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
        }
    }

    /// What the guides' facts mirror; any change updates them.
    private var settingsState: [String] {
        [ai.map { "\($0.choice.rawValue) \($0.onDevice?.isAvailable == true) \($0.localStore.state == .ready)" } ?? "",
         PrinterLibrary.shared.selected?.id.uuidString ?? "", ProjectsStore.shared.usesChosenFolder.description,
         guides?.showsTips.description ?? ""]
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
