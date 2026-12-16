// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ProjectFormat
import ProjectStore
import ForgeUI

/// Library's tab: a navigation stack of folders and project pages (forge-ios#211). The main
/// Library tab starts at the root; an iPad sidebar row starts at its kind or folder.
struct LibraryStack: View {
    var filter: LibraryFilter?
    /// The Settings button, on a tab (`nil` in tests).
    var showingSettings: Binding<Bool>?
    @State private var path: [LibraryPage] = []

    var body: some View {
        NavigationStack(path: $path) {
            ProjectsView(filter: filter, path: $path)
                .toolbar {
                    if let showingSettings {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Settings", systemImage: "gearshape") { showingSettings.wrappedValue = true }
                        }
                    }
                }
                .navigationDestination(for: LibraryPage.self) { LibraryPageView(page: $0, path: $path) }
        }
    }
}

/// Library (forge D-33, D-12; forge-ios#211): the person's folders as the Files app shows them,
/// inferred without moving anything (forge D-12). With several folders the root lists them as
/// locations; with one, it shows that folder's contents. The title menu chooses where new
/// projects save; ＋ starts a plate, imports a file or adds a folder.
struct ProjectsView: View {
    /// A sidebar row's kind or folder; `nil` for Library's root.
    var filter: LibraryFilter?
    @Binding var path: [LibraryPage]
    @Environment(ProjectsStore.self) private var store
    @Environment(AppRouter.self) private var router
    @State private var picker = LibraryPicker()
    @State private var addedFolder: URL?
    @State private var importError: String?
    @State private var showingImportError = false
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleMenu {
                LibraryTitleMenu(store: store) { picker.show(.folder) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    LibraryAddMenu(newPlate: newPlate, importFile: { picker.show(.file) }, addFolder: { picker.show(.folder) })
                }
            }
            .fileImporter(
                isPresented: $picker.isPresented,
                allowedContentTypes: picker.allowedContentTypes,
                allowsMultipleSelection: picker.allowsMultipleSelection
            ) { result in
                switch picker.outcome(of: result) {
                case .addFolder(let url): addedFolder = url
                case .importFiles(let urls): Task { await importFiles(urls) }
                case .nothing: break
                }
            }
            .addFolderQuestion(folder: $addedFolder, store: store)
            .alert("Couldn't import the file", isPresented: $showingImportError, presenting: importError) { _ in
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
                path = [.project(url)]
            }
    }

    private var allProjects: [Project] {
        guard case .loaded(let root) = store.state else { return [] }
        return root.allProjects
    }

    private var title: String {
        switch filter {
        case .models: String(localized: "Models")
        case .prints: String(localized: "Prints")
        case .captures: String(localized: "Captures")
        case .folder(let id): store.folders.first { $0.id == id }?.name ?? String(localized: "Library")
        case .all, nil: String(localized: "Library")
        }
    }

    /// Another screen asked Library for a kind or a folder: its page on top of the root.
    private func show(_ request: LibraryFilter) {
        switch request {
        case .all: path = []
        case .models: path = [.kind(.models)]
        case .prints: path = [.kind(.prints)]
        case .captures: path = [.kind(.captures)]
        case .folder(let id):
            guard let folder = store.folders.first(where: { $0.id == id }) else { return }
            path = store.folders.count > 1 ? [.folder(folder.url)] : []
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
                Button("Read Again") { Task { await store.refresh(force: true) } }.actionButton(.primary)
            }
        case .loaded(let library) where library.isEmpty && !store.isRefreshing && filter == nil:
            EmptyLibraryView(saveFolder: store.saveFolder,
                             findModel: { router.tab = .discover },
                             importFile: { picker.show(.file) },
                             addFolder: { picker.show(.folder) })
                .safeAreaInset(edge: .top) { ContinueSection().padding(.horizontal, Tokens.Spacing.l) }
        case .loaded(let library):
            browser(library)
        }
    }

    @ViewBuilder private func browser(_ merged: ProjectGroup) -> some View {
        switch filter {
        case .models, .prints, .captures:
            LibraryBrowser(library: merged, key: "", fixedScope: filter.flatMap(LibraryScope.init), store: store, path: $path)
        case .folder(let id):
            if let folder = store.folders.first(where: { $0.id == id }), let library = store.libraries[id] {
                LibraryBrowser(library: library, key: LibraryFolder.path(of: folder.url), wholeLibrary: merged, store: store, path: $path)
            } else {
                ReadingFolder(store: store)
            }
        case .all, nil:
            if store.folders.count > 1 {
                LibraryBrowser(library: locationsRoot(merged), key: "library", labels: locationLabels, showsContinue: true,
                               store: store, path: $path)
            } else {
                LibraryBrowser(library: merged, key: LibraryFolder.path(of: merged.url), showsContinue: true, store: store, path: $path)
            }
        }
    }

    /// Library's root with several folders: each one a folder (still empty while it's read).
    private func locationsRoot(_ merged: ProjectGroup) -> ProjectGroup {
        let groups = store.locations.map { location in
            location.library ?? ProjectGroup(url: location.folder.url, name: location.folder.name, groups: [], projects: [], files: [])
        }
        return ProjectGroup(url: merged.url, name: String(localized: "Library"), groups: groups, projects: [], files: [])
    }

    private var locationLabels: LibraryLabels {
        var labels = LibraryLabels()
        for folder in store.folders {
            labels.names[folder.url] = folder.name
            labels.details[folder.url] = folder.isSaveLocation ? String(localized: "\(folder.place) · saving here") : folder.place
        }
        return labels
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
            // A file in iCloud downloads while it's copied: off the main thread.
            try await Task.detached {
                try FileManager.default.createDirectory(at: staged, withIntermediateDirectories: true)
                for url in urls {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    try FileManager.default.copyItem(at: url, to: staged.appendingPathComponent(url.lastPathComponent))
                }
                let sources = urls.map { ImportedSource(file: $0.lastPathComponent) }
                try JSONEncoder.forge.encode(ForgeProjectFile(name: name, sources: sources))
                    .write(to: staged.appendingPathComponent(ProjectLayout.forgeFileName))
            }.value
            let project = try await ProjectWriter.createProject(named: name, from: staged, in: store.saveLocation)
            await store.refresh(force: true)
            path = [.project(project)]
        } catch {
            importError = error.localizedDescription
            showingImportError = true
        }
    }
}

extension LibraryScope {
    /// A sidebar kind as a scope.
    init?(_ filter: LibraryFilter) {
        switch filter {
        case .models: self = .models
        case .prints: self = .prints
        case .captures: self = .captures
        case .all, .folder: return nil
        }
    }
}

/// Library's one file picker, for a folder to add or files to import. What it picks is kept
/// apart from whether it shows: SwiftUI sets `isPresented` to false before it calls the
/// completion, so the completion can't tell the two kinds apart by that (forge-ios#176).
struct LibraryPicker {
    enum Kind { case folder, file }
    enum Outcome: Equatable {
        case addFolder(URL)
        case importFiles([URL])
        case nothing
    }

    static let importTypes: [UTType] = ["stl", "3mf", "obj", "step", "stp", "gcode", "bgcode", "gco"]
        .compactMap { UTType(filenameExtension: $0) }

    private(set) var kind = Kind.file
    var isPresented = false

    mutating func show(_ kind: Kind) {
        self.kind = kind
        isPresented = true
    }

    var allowedContentTypes: [UTType] { kind == .folder ? [.folder] : Self.importTypes }
    var allowsMultipleSelection: Bool { kind == .file }

    /// What to do with what was picked.
    func outcome(of result: Result<[URL], any Error>) -> Outcome {
        guard case .success(let urls) = result, let first = urls.first else { return .nothing }
        return kind == .folder ? .addFolder(first) : .importFiles(urls)
    }
}

/// A page pushed on Library's stack: a folder, a project, or a kind across Library, read
/// from the store (so a re-read updates it). The title menu lists the folders above it.
struct LibraryPageView: View {
    let page: LibraryPage
    @Binding var path: [LibraryPage]
    @Environment(ProjectsStore.self) private var store

    var body: some View {
        Group {
            switch page {
            case .folder(let url):
                if let group = store.group(at: url) {
                    LibraryBrowser(library: group, key: LibraryFolder.path(of: url), wholeLibrary: merged, store: store, path: $path)
                } else {
                    ReadingFolder(store: store)
                }
            case .project(let url):
                if let project = store.project(at: url) {
                    ProjectDetailView(project: project, store: store)
                } else {
                    ReadingFolder(store: store, missing: "This project isn't in Library")
                }
            case .kind(let scope):
                if let merged {
                    LibraryBrowser(library: merged, key: "", fixedScope: scope, store: store, path: $path)
                } else {
                    ReadingFolder(store: store)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarTitleMenu { pathMenu }
    }

    private var merged: ProjectGroup? {
        if case .loaded(let library) = store.state { library } else { nil }
    }

    private var url: URL? {
        switch page {
        case .folder(let url), .project(let url): url
        case .kind: nil
        }
    }

    private var title: String {
        switch page {
        case .folder(let url):
            if let folder = store.folders.first(where: { LibraryFolder.path(of: $0.url) == LibraryFolder.path(of: url) }) { return folder.name }
            return url.lastPathComponent
        case .project(let url): return url.lastPathComponent
        case .kind(let scope): return String(localized: scope.title)
        }
    }

    /// Files' path menu: the folders above this page, nearest first, then Library.
    @ViewBuilder private var pathMenu: some View {
        if let url {
            let parents = store.parents(of: url)
            ForEach(parents.reversed()) { parent in
                Button(name(of: parent), systemImage: "folder") { jump(to: parent.url) }
            }
        }
        Button("Library", systemImage: "books.vertical") { path = [] }
    }

    private func name(of group: ProjectGroup) -> String {
        store.folders.first { LibraryFolder.path(of: $0.url) == LibraryFolder.path(of: group.url) }?.name ?? group.name
    }

    /// Back to a folder above: the page already on the stack, Library's root when it's the only
    /// location, or that folder's page.
    private func jump(to url: URL) {
        let target = LibraryPage.folder(url)
        if let index = path.firstIndex(of: target) {
            path.removeLast(path.count - index - 1)
        } else if store.folders.count <= 1, store.folders.first.map({ LibraryFolder.path(of: $0.url) == LibraryFolder.path(of: url) }) == true {
            path = []
        } else {
            path = [target]
        }
    }
}

/// A page whose folder isn't read yet (or is gone).
struct ReadingFolder: View {
    let store: ProjectsStore
    var missing: LocalizedStringKey = "This folder isn't in Library"

    var body: some View {
        if store.isRefreshing || store.state == .loading {
            ProgressView()
        } else {
            ContentUnavailableView(missing, systemImage: "questionmark.folder",
                                   description: Text("It may have been moved or deleted."))
        }
    }
}

extension ProjectGroup {
    var isEmpty: Bool { groups.isEmpty && projects.isEmpty && files.isEmpty }
}

/// The picture for an item: a folder, or the thumbnail of its cover file with a project mark.
struct LibraryItemImage: View {
    let item: LibraryItem
    let store: ProjectsStore
    var side: CGFloat
    var cornerRadius: CGFloat

    var body: some View {
        Group {
            if case .folder = item {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.fill.tertiary)
                    .overlay {
                        Image(systemName: "folder.fill")
                            .font(.system(size: side * 0.4))
                            .foregroundStyle(.tint)
                    }
            } else {
                LibraryThumbnail(file: item.coverFile ?? capturePhoto, location: store.location(of: item.id), side: side)
                    .clipShape(.rect(cornerRadius: cornerRadius))
            }
        }
        .accessibilityHidden(true)
    }

    /// A capture with no model yet is pictured by its newest capture's first photo.
    private var capturePhoto: ProjectFile? {
        guard let project = item.project,
              let photo = LibraryDetails.shared.details[project.url]?.captures.first(where: { $0.cover != nil })?.cover else { return nil }
        return ProjectFile(url: photo, kind: .model, folder: ProjectLayout.capturesFolder, size: nil, modified: nil)
    }
}

/// A card: the picture, the name and one line in words. Projects carry a project mark.
struct LibraryCard: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?
    var name: String?
    var detail: String?
    var isOpening = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            LibraryItemImage(item: item, store: store, side: 240, cornerRadius: Tokens.Radius.l)
                .aspectRatio(1, contentMode: .fit)
                .overlay(alignment: .topLeading) { badge }
                .overlay {
                    if isOpening { ProgressView().controlSize(.large).padding().background(.thinMaterial, in: .circle) }
                }
            Text(name ?? item.name).font(.subheadline.weight(.semibold)).lineLimit(2).truncationMode(.middle)
            Text(detail ?? item.summary(details)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var badge: some View {
        if item.isCapture(details) {
            ItemBadge(title: "Capture", systemImage: "camera.viewfinder")
        } else if case .project = item {
            ItemBadge(title: "Project", systemImage: "folder")
        }
    }
}

private struct ItemBadge: View {
    let title: LocalizedStringKey
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, Tokens.Spacing.s).padding(.vertical, Tokens.Spacing.xxs)
            .background(.thinMaterial, in: .capsule)
            .padding(Tokens.Spacing.s)
    }
}

/// A row of the list view: the picture, the name, one line in words, and ⓘ (or a chevron for
/// a folder).
struct LibraryRow: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?
    var name: String?
    var detail: String?
    var isOpening = false
    let open: () -> Void
    let getInfo: () -> Void

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Button(action: open) {
                HStack(spacing: Tokens.Spacing.m) {
                    LibraryItemImage(item: item, store: store, side: Tokens.Size.thumbnail, cornerRadius: Tokens.Radius.m)
                        .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(name ?? item.name).lineLimit(2).truncationMode(.middle)
                        Text(detail ?? item.summary(details)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    if isOpening { ProgressView() }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            if case .folder = item {
                Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            } else {
                Button("Get Info", systemImage: "info.circle", action: getInfo)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, Tokens.Spacing.xxs)
    }
}

/// Under the cards: the folders still being read, or why the last read stopped short.
struct ReadingStatus: View {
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
            Button("Find a Model", action: findModel)
                .actionButton(.primary)
            Button("Import a File", action: importFile)
            Button("Use a Folder You Already Have", action: addFolder)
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
    /// The name in lists and columns: a file's with its extension.
    var displayName: String {
        if case .file(let file, _) = self { return file.name }
        return name
    }

    /// A capture with nothing else: its card says Capture.
    func isCapture(_ details: ProjectDetails?) -> Bool {
        switch self {
        case .folder: false
        case .file(let file, _): file.folder.hasPrefix(ProjectLayout.capturesFolder) || file.isUSDZ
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
        case .folder(let group):
            let count = group.groups.count + group.projects.count + group.files.count
            return count == 1 ? String(localized: "1 item") : String(localized: "\(count) items")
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
