// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// Library's tab, rebuilt (forge D-33, D-12; `scene.library`): the person's folders as Files
/// shows them, read without moving anything. With several folders the root lists them as
/// locations; with one, that folder's contents. The title menu chooses where new projects save;
/// + starts a plate, imports a model, adds a folder or finds one; Settings sits last. An iPad
/// sidebar row starts it at a kind or a location instead.
struct LibraryView: View {
    let keptPlates: KeptPlates
    let discover: DiscoverModel
    let sites: DiscoverSites
    let printers: PrinterLibrary
    /// A sidebar row's kind or location; nil for Library's root.
    var filter: LibraryFilter?
    /// The Settings button; nil in tests.
    var showingSettings: Binding<Bool>?
    @State private var path = NavigationPath()
    @State private var picker = LibraryPicker()
    @State private var addedFolder: URL?
    @State private var importError: String?
    @State private var showingImportError = false
    @State private var saveFolderID: LibraryFolder.ID?
    @State private var info: LibraryItem?
    @State private var showsInfo = false
    @Namespace private var zoom
    @Environment(ProjectsStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
            root
                .toolbarTitleMenu {
                    LibrarySaveLocationMenuView(store: store, saveFolderID: $saveFolderID) { picker.show(.folder) }
                }
                .navigationDestination(for: LibraryPage.self) { page in
                    LibraryDestinationView(page: page, keptPlates: keptPlates, printers: printers, path: $path, info: $info, zoom: zoom)
                }
                .modelPageDestination(discover: discover, projects: store, sites: sites)
        }
        // Get Info, for the whole stack as Files has it: on the stack rather than on a page, where
        // it would push the page's sticky bar down.
        .inspector(isPresented: $showsInfo) {
            if let info {
                LibraryInfoPageView(item: info, store: store, printers: printers, name: store.locationLabels.names[info.id]) {
                    showsInfo = false
                }
                .inspectorColumnWidth(min: 300, ideal: Tokens.Size.inspectorWidth, max: 420)
                .presentationDetents([.medium, .large])
            }
        }
        .onChange(of: info) { _, item in showsInfo = item != nil }
        .onChange(of: showsInfo) { _, shown in if !shown { info = nil } }
        // Get Info closes when a re-read no longer finds its item (moved or deleted in Files).
        .onChange(of: store.state) { _, _ in
            if let item = info, !isListed(item) { info = nil }
        }
        .fileImporter(isPresented: $picker.isPresented, allowedContentTypes: picker.allowedContentTypes,
                      allowsMultipleSelection: picker.allowsMultipleSelection) { result in
            switch picker.outcome(of: result) {
            case .addFolder(let url): addedFolder = url
            case .importFiles(let urls): Task { await importFiles(urls) }
            case .nothing: break
            }
        }
        .addFolderQuestion(folder: $addedFolder, store: store)
        .alert("Couldn't Import the File", isPresented: $showingImportError, presenting: importError) { _ in
            Button("OK") {}
        } message: { error in
            Text(error)
        }
        .task {
            await store.refresh()
            ProjectIndex.updateSpotlight(projects: allProjects)
        }
        .onReceive(NotificationCenter.default.publisher(for: SharedImports.didFile)) { _ in
            Task { await store.refresh(force: true) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refresh() } }
        }
        .onChange(of: router.libraryFilter, initial: true) { _, request in
            guard filter == nil, let request else { return }
            router.libraryFilter = nil
            show(request)
        }
        .onChange(of: router.project, initial: true) { _, url in
            guard filter == nil, let url else { return }
            router.project = nil
            path = NavigationPath([LibraryPage.project(url)])
        }
        .onChange(of: router.libraryLink, initial: true) { _, link in
            guard filter == nil, let link else { return }
            router.libraryLink = nil
            switch link {
            case .page(let page): path = NavigationPath([page])
            case .modelPage(let route): path = NavigationPath([route])
            }
        }
        .onChange(of: store.saveFolder.id, initial: true) { _, id in saveFolderID = id }
        .onChange(of: saveFolderID) { _, id in
            if let id, id != store.saveFolder.id { store.setSaveLocation(id) }
        }
    }

    private var rootActions: LibraryRootActions {
        LibraryRootActions(newPlate: { openWorkspace.empty(title: String(localized: "Plate")) },
                           importModel: { picker.show(.file) },
                           addFolder: { picker.show(.folder) },
                           findModel: { router.tab = .discover },
                           settings: showingSettings.map { binding in { binding.wrappedValue = true } })
    }

    @ViewBuilder private var root: some View {
        switch store.state {
        case .loading:
            LibraryLoadingView(location: store.locationName)
                .navigationTitle("Library")
                .toolbar { LibraryRootToolbar(actions: rootActions) { EmptyView() } }
        case .failed(let message):
            ContentUnavailableView {
                Label("Can't Read the Folder", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") { Task { await store.refresh(force: true) } }
                    .actionButton(.primary)
            }
            .navigationTitle("Library")
            .toolbar { LibraryRootToolbar(actions: rootActions) { EmptyView() } }
        case .loaded(let merged) where filter != nil:
            filtered(merged)
        case .loaded(let library) where library.isEmpty && !store.isRefreshing:
            LibraryEmptyView(savePlace: store.folders.isEmpty ? nil : store.saveFolder.placeAndName,
                             findModel: rootActions.findModel, importModel: rootActions.importModel, addFolder: rootActions.addFolder)
                .safeAreaInset(edge: .top) { LibraryContinueCardView(store: keptPlates).padding(.horizontal) }
                .navigationTitle("Library")
                .toolbar { LibraryRootToolbar(actions: rootActions) { EmptyView() } }
        case .loaded(let merged):
            if store.folders.count > 1 {
                LibraryBrowserView(library: store.locationsRoot(merged), key: "library", title: Text("Library"),
                                   labels: store.locationLabels, root: rootActions, keptPlates: keptPlates, printers: printers,
                                   path: $path, info: $info, zoom: zoom)
            } else {
                LibraryBrowserView(library: merged, key: LibraryFolder.path(of: merged.url), title: Text("Library"),
                                   root: rootActions, keptPlates: keptPlates, printers: printers, path: $path, info: $info, zoom: zoom)
            }
        }
    }

    /// A sidebar row's root: everything of one kind, or one location's contents.
    @ViewBuilder private func filtered(_ merged: ProjectGroup) -> some View {
        switch filter {
        case .models, .prints, .captures:
            let scope = filter.flatMap(LibraryScope.init) ?? .all
            LibraryBrowserView(library: merged, key: "", title: Text(scope.libraryTitle), fixedScope: scope, root: rootActions,
                               showsContinue: false, keptPlates: keptPlates, printers: printers, path: $path, info: $info, zoom: zoom)
        case .folder(let id):
            if let folder = store.folders.first(where: { $0.id == id }), let library = store.libraries[id] {
                LibraryBrowserView(library: library, key: LibraryFolder.path(of: folder.url), title: Text(folder.name), wholeLibrary: merged,
                                   root: rootActions, showsContinue: false, keptPlates: keptPlates, printers: printers,
                                   path: $path, info: $info, zoom: zoom)
            } else {
                LibraryMissingView(store: store).navigationTitle(Text("Library"))
            }
        case .all, nil:
            EmptyView()
        }
    }

    /// Whether Library's last read still lists the item; true while it's reading.
    private func isListed(_ item: LibraryItem) -> Bool {
        guard case .loaded(let root) = store.state else { return true }
        switch item {
        case .folder(let group): return store.group(at: group.url) != nil
        case .project(let project): return store.project(at: project.url) != nil
        case .file(let file, let project):
            if let project { return store.project(at: project.url)?.files.contains { $0.url == file.url } ?? false }
            return root.allLooseFiles.contains { $0.url == file.url }
        }
    }

    private var allProjects: [Project] {
        guard case .loaded(let root) = store.state else { return [] }
        return root.allProjects
    }

    /// Another screen asked Library for a kind or a folder: its page on top of the root.
    private func show(_ request: LibraryFilter) {
        switch request {
        case .all: path = NavigationPath()
        case .models: path = NavigationPath([LibraryPage.kind(.models)])
        case .prints: path = NavigationPath([LibraryPage.kind(.prints)])
        case .captures: path = NavigationPath([LibraryPage.kind(.captures)])
        case .folder(let id):
            guard let folder = store.folders.first(where: { $0.id == id }) else { return }
            path = store.folders.count > 1 ? NavigationPath([LibraryPage.folder(folder.url)]) : NavigationPath()
        }
    }

    /// Copies the picked files into a new project in the save location and opens its page.
    private func importFiles(_ urls: [URL]) async {
        do {
            path = NavigationPath([LibraryPage.project(try await LibraryImporter.importFiles(urls, store: store))])
        } catch {
            importError = error.localizedDescription
            showingImportError = true
        }
    }
}
