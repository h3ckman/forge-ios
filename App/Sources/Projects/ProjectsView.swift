// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ProjectFormat
import ProjectStore
import ForgeUI

/// Library (forge D-33 update, D-12 rev 6; round 3 Flow 2): everything in the person's
/// folders as cards, inferred without moving anything (forge D-12). The title menu chooses
/// where new projects save; ＋ starts a plate, imports a file or adds a folder.
struct ProjectsView: View {
    @State private var store = ProjectsStore.shared
    @State private var router = AppRouter.shared
    @State private var details = LibraryDetails.shared
    @AppStorage("library.sort") private var sort = LibrarySort.lastTouched
    @AppStorage("library.layout") private var layout = LibraryLayout.grid
    @AppStorage("library.groupByProject") private var groupsByProject = true
    @State private var scope = LibraryScope.all
    @State private var folderFilter: LibraryFolder.ID?
    @State private var query = ""
    @State private var picking: Picking?
    @State private var addedFolder: URL?
    @State private var importError: String?
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.scenePhase) private var scenePhase

    enum Picking { case folder, file }

    var body: some View {
        content
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleMenu {
                LibraryTitleMenu(store: store) { picking = .folder }
            }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if showsLibrary {
                        LibrarySortMenu(sort: $sort, layout: $layout, groupsByProject: $groupsByProject)
                    }
                    LibraryAddMenu(newPlate: newPlate, importFile: { picking = .file }, addFolder: { picking = .folder })
                }
            }
            .fileImporter(
                isPresented: Binding(get: { picking != nil }, set: { if !$0 { picking = nil } }),
                allowedContentTypes: picking == .folder ? [.folder] : Self.importTypes,
                allowsMultipleSelection: picking == .file
            ) { result in
                let mode = picking
                picking = nil
                guard case .success(let urls) = result, !urls.isEmpty else { return }
                if mode == .folder { addedFolder = urls[0] } else { Task { await importFiles(urls) } }
            }
            .fileDialogDefaultDirectory(store.saveLocation.url)
            .addFolderQuestion(folder: $addedFolder, store: store)
            .alert("Couldn't import the file", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
                Button("OK") { importError = nil }
            } message: {
                Text(importError ?? "")
            }
            .task {
                await store.refresh()
                ProjectIndex.updateSpotlight(projects: allProjects)
            }
            .task(id: allProjects.map(\.id)) {
                await details.load(allProjects, location: store.location(of:))
            }
            .navigationDestination(item: Binding(get: { router.project.flatMap(project(at:)) }, set: { if $0 == nil { router.project = nil } })) {
                ProjectDetailView(project: $0, store: store)
            }
            .navigationDestination(for: LibraryItem.self) { ProjectDetailView(item: $0, store: store) }
            .onReceive(NotificationCenter.default.publisher(for: SharedImports.didFile)) { _ in
                Task { await store.refresh(force: true) }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await store.refresh() } }
            }
            .onChange(of: router.libraryFilter, initial: true) { _, filter in
                guard let filter else { return }
                apply(filter)
                router.libraryFilter = nil
            }
    }

    static let importTypes: [UTType] = ["stl", "3mf", "obj", "step", "stp", "gcode", "bgcode", "gco"]
        .compactMap { UTType(filenameExtension: $0) }

    private var allProjects: [Project] {
        guard case .loaded(let root) = store.state else { return [] }
        return root.allProjects
    }

    /// A project Spotlight or Shortcuts asked for, by its folder.
    private func project(at url: URL) -> Project? {
        allProjects.first { $0.url.standardizedFileURL.path(percentEncoded: false) == url.standardizedFileURL.path(percentEncoded: false) }
    }

    /// The cards are on screen (not the reading, failed or empty state).
    private var showsLibrary: Bool {
        guard case .loaded(let library) = store.state else { return false }
        return !library.isEmpty || store.isRefreshing
    }

    private func apply(_ filter: LibraryFilter) {
        folderFilter = nil
        switch filter {
        case .all: scope = .all
        case .models: scope = .models
        case .prints: scope = .prints
        case .captures: scope = .captures
        case .folder(let id):
            scope = .all
            folderFilter = id
        }
    }

    @ViewBuilder private var content: some View {
        switch store.state {
        case .loading:
            ContentUnavailableView {
                ProgressView()
                Text("Reading \(store.locationName)…")
            } description: {
                Text("Thingforge lists the folder without downloading your files.")
            }
        case .failed(let message):
            ContentUnavailableView {
                Label("Can't read the folder", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Read Again") { Task { await store.refresh(force: true) } }.buttonStyle(.borderedProminent)
            }
        case .loaded(let library) where library.isEmpty && !store.isRefreshing:
            EmptyLibraryView(saveFolder: store.saveFolder,
                             findModel: { router.tab = .discover },
                             importFile: { picking = .file },
                             addFolder: { picking = .folder })
        case .loaded(let library):
            LibraryContentView(
                contents: LibraryContents(library: library, scope: scope, query: query, sort: sort, groupsByProject: groupsByProject,
                                          folder: folderFilter.flatMap { id in store.folders.first { $0.id == id }?.url },
                                          details: details.details),
                store: store, layout: layout, scope: $scope, folderFilter: $folderFilter,
                searchEverywhere: { router.searchQuery = query }
            )
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search your library")
            .refreshable { await store.refresh(force: true) }
        }
    }

    private func newPlate() {
        openWorkspace.empty(title: String(localized: "Plate"))
    }

    /// Copies the picked files into a new project in the save location (Forge never moves the
    /// originals, D-12) and opens its page.
    private func importFiles(_ urls: [URL]) async {
        let name = urls[0].deletingPathExtension().lastPathComponent
        let staged = FileManager.default.temporaryDirectory.appendingPathComponent("Import-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staged) }
        do {
            try FileManager.default.createDirectory(at: staged, withIntermediateDirectories: true)
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                try FileManager.default.copyItem(at: url, to: staged.appendingPathComponent(url.lastPathComponent))
            }
            let sources = urls.map { ImportedSource(file: $0.lastPathComponent) }
            try JSONEncoder.forge.encode(ForgeProjectFile(name: name, sources: sources))
                .write(to: staged.appendingPathComponent(ProjectLayout.forgeFileName))
            let project = try await ProjectWriter.createProject(named: name, from: staged, in: store.saveLocation)
            await store.refresh(force: true)
            router.project = project
        } catch {
            importError = error.localizedDescription
        }
    }
}

extension ProjectGroup {
    var isEmpty: Bool { groups.isEmpty && projects.isEmpty && files.isEmpty }
}

extension View {
    /// The system folder picker for the projects folder, opening in the current folder rather
    /// than Recents (where a folder can't be picked).
    func projectsFolderPicker(isPresented: Binding<Bool>, store: ProjectsStore,
                              onPick: @escaping @MainActor () -> Void = {}) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            Task {
                await store.choose(url)
                onPick()
            }
        }
        .fileDialogDefaultDirectory(store.location.url)
    }
}

/// The scope picker, the cards (grid or list), *Search everywhere*, and *Folders*.
struct LibraryContentView: View {
    let contents: LibraryContents
    let store: ProjectsStore
    let layout: LibraryLayout
    @Binding var scope: LibraryScope
    @Binding var folderFilter: LibraryFolder.ID?
    let searchEverywhere: () -> Void
    @State private var width: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let items = contents.items
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                Picker("Show", selection: $scope) {
                    ForEach(LibraryScope.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                if let folder = filteredFolder {
                    HStack {
                        Label(folder.name, systemImage: "folder").font(.subheadline.weight(.semibold))
                        Spacer()
                        Button("Show All") { folderFilter = nil }
                    }
                }

                if items.isEmpty {
                    nothingHere
                } else if layout == .grid {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m, alignment: .top), count: columns),
                              spacing: Tokens.Spacing.l) {
                        ForEach(items) { item in
                            NavigationLink(value: item) { LibraryCard(item: item, store: store, details: details(item)) }
                                .buttonStyle(.plain)
                        }
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(items) { item in
                            NavigationLink(value: item) { LibraryRow(item: item, store: store, details: details(item)) }
                                .buttonStyle(.plain)
                            if item.id != items.last?.id { Divider().padding(.leading, Tokens.Size.thumbnail + Tokens.Spacing.m) }
                        }
                    }
                }

                if !query.isEmpty {
                    Button(action: searchEverywhere) {
                        Label("Search everywhere for “\(query)”", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, Tokens.Spacing.s)
                    }
                }

                if store.folders.count > 1, query.isEmpty {
                    FoldersSection(store: store, folderFilter: $folderFilter)
                }

                ReadingStatus(store: store)
            }
            .padding(.horizontal, Tokens.Spacing.l)
            .padding(.bottom, Tokens.Spacing.xl)
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }

    private var query: String { contents.query.trimmingCharacters(in: .whitespaces) }

    private var filteredFolder: LibraryFolder? {
        folderFilter.flatMap { id in store.folders.first { $0.id == id } }
    }

    private func details(_ item: LibraryItem) -> ProjectDetails? {
        item.project.flatMap { contents.details[$0.url] }
    }

    /// Two columns on a phone (one at the largest text sizes), three or more on an iPad.
    private var columns: Int {
        if width < WorkspaceLayout.mediumMinWidth { return typeSize.isAccessibilitySize ? 1 : 2 }
        let minimum: CGFloat = typeSize.isAccessibilitySize ? 300 : 210
        return max(3, Int((width - 2 * Tokens.Spacing.l) / minimum))
    }

    @ViewBuilder private var nothingHere: some View {
        if query.isEmpty {
            ContentUnavailableView {
                Label(emptyScopeTitle, systemImage: "square.on.square")
            } description: {
                Text("Nothing here yet.")
            }
        } else {
            ContentUnavailableView.search(text: query)
        }
    }

    private var emptyScopeTitle: LocalizedStringKey {
        switch scope {
        case .all: "No projects"
        case .models: "No models"
        case .prints: "No prints"
        case .captures: "No captures"
        }
    }
}

/// A card: the thumbnail, the name and one line in words.
struct LibraryCard: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            LibraryThumbnail(file: item.coverFile, location: store.location(of: item.id), side: 240)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                .overlay(alignment: .topLeading) {
                    if item.isCapture(details) {
                        Label("Capture", systemImage: "camera.viewfinder")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, Tokens.Spacing.s).padding(.vertical, Tokens.Spacing.xxs)
                            .background(.thinMaterial, in: .capsule)
                            .padding(Tokens.Spacing.s)
                    }
                }
            Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(2).truncationMode(.middle)
            Text(item.summary(details)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A row of the list view.
struct LibraryRow: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            LibraryThumbnail(file: item.coverFile, location: store.location(of: item.id), side: Tokens.Size.thumbnail)
                .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.name).lineLimit(2).truncationMode(.middle)
                Text(item.summary(details)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.vertical, Tokens.Spacing.s)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Every folder Library reads, the save location marked; one tap shows only its projects.
private struct FoldersSection: View {
    let store: ProjectsStore
    @Binding var folderFilter: LibraryFolder.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("Folders").font(.title3.weight(.semibold))
            ForEach(store.folders) { folder in
                Button { folderFilter = folder.id } label: {
                    HStack {
                        Label {
                            VStack(alignment: .leading) {
                                Text(folder.name)
                                Text(folder.place).font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "folder")
                        }
                        Spacer()
                        if folder.isSaveLocation {
                            Text("Saving here").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, Tokens.Spacing.xs)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, Tokens.Spacing.m)
    }
}

/// Under the cards: the folders still being read, or why the last read stopped short.
private struct ReadingStatus: View {
    let store: ProjectsStore

    var body: some View {
        if store.isRefreshing, !store.unreadFolders.isEmpty {
            Label {
                Text(store.unreadFolders.count == 1
                     ? "Reading \(store.unreadFolders[0])…"
                     : "Reading \(store.unreadFolders.count) more folders…")
            } icon: {
                ProgressView()
            }
            .foregroundStyle(.secondary)
        } else if let notice = store.notice {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(notice).font(.callout).foregroundStyle(.secondary)
                Button("Read Again", systemImage: "arrow.clockwise") { Task { await store.refresh(force: true) } }
            }
        }
    }
}

/// A fresh install's Library (round 3, 2.5): what Library is, the ways in, and where new
/// projects save, without asking.
struct EmptyLibraryView: View {
    let saveFolder: LibraryFolder?
    let findModel: () -> Void
    let importFile: () -> Void
    let addFolder: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Everything you have, in one place", systemImage: "square.on.square")
        } description: {
            Text("Models you find or make, their prints and captures. Each one is a tap from the plate.")
        } actions: {
            VStack(spacing: Tokens.Spacing.m) {
                Button("Find a Model", action: findModel)
                    .buttonStyle(.borderedProminent)
                Button("Import a File", action: importFile)
                    .buttonStyle(.bordered)
                Button("Use a folder you already have", action: addFolder)
                    .buttonStyle(.borderless)
                    .padding(.top, Tokens.Spacing.s)
            }
            .controlSize(.large)
        }
        .safeAreaInset(edge: .bottom) {
            if let saveFolder {
                Label("New projects save to \(saveFolder.placeAndName)", systemImage: "folder")
                    .font(.footnote).foregroundStyle(.secondary)
                    .padding(Tokens.Spacing.l)
            }
        }
    }
}

extension LibraryItem {
    /// A capture with nothing else: its card says Capture.
    func isCapture(_ details: ProjectDetails?) -> Bool {
        switch self {
        case .file(let file, _): file.folder.hasPrefix(ProjectLayout.capturesFolder)
        case .project(let project):
            !(details?.captures.isEmpty ?? true)
                && !project.files.contains { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
        }
    }

    /// One line in words: "1 model · prints in 3 h 12 m", "Capture · 3 photos · 4 sizes".
    func summary(_ details: ProjectDetails?) -> String {
        if isCapture(details), let capture = details?.captures.first {
            var parts = [String(localized: "Capture")]
            if capture.photos > 0 { parts.append(capture.photos == 1 ? String(localized: "1 photo") : String(localized: "\(capture.photos) photos")) }
            if capture.dimensions > 0 { parts.append(capture.dimensions == 1 ? String(localized: "1 size") : String(localized: "\(capture.dimensions) sizes")) }
            return parts.joined(separator: " · ")
        }
        switch self {
        case .file(let file, _):
            var parts = [file.kind == .gcode ? String(localized: "G-code") : file.url.pathExtension.uppercased()]
            if let size = file.size { parts.append(size.formatted(.byteCount(style: .file))) }
            return parts.joined(separator: " · ")
        case .project(let project):
            var parts: [String] = []
            let models = project.files.count { $0.kind == .model && !$0.folder.hasPrefix(ProjectLayout.capturesFolder) }
            if models > 0 { parts.append(models == 1 ? String(localized: "1 model") : String(localized: "\(models) models")) }
            let newestPrint = project.files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
            if let newestPrint, let duration = details?.prints[newestPrint.url]?.duration {
                parts.append(String(localized: "prints in \(duration.formatted(.units(allowed: [.hours, .minutes], width: .narrow)))"))
            } else if project.gcodeCount > 0 {
                parts.append(project.gcodeCount == 1 ? String(localized: "1 print") : String(localized: "\(project.gcodeCount) prints"))
            } else if models > 0 {
                parts.append(String(localized: "not sliced yet"))
            }
            if let captures = details?.captures.count, captures > 0 { parts.append(captures == 1 ? String(localized: "1 capture") : String(localized: "\(captures) captures")) }
            return parts.joined(separator: " · ")
        }
    }
}
