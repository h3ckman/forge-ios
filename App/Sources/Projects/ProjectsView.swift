// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ProjectFormat
import ForgeUI

/// The Projects tab (forge-ios#5): the projects folder as groups, projects, and Unsorted,
/// inferred without moving anything (forge D-12).
struct ProjectsView: View {
    @State private var store = ProjectsStore.shared
    @State private var router = AppRouter.shared
    @State private var choosingFolder = false
    @State private var query = ""
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .safeAreaInset(edge: .top) {
                if showsList { GuideTipView("tour.projects").padding(.horizontal, Tokens.Spacing.l) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Folder", systemImage: "folder.badge.gearshape") {
                        Section(store.locationName) {
                            Button("Choose Folder…", systemImage: "folder") { choosingFolder = true }
                            if store.usesChosenFolder {
                                Button("Use This Device", systemImage: "internaldrive") { Task { await store.useThisDevice() } }
                            }
                            Button("Read Again", systemImage: "arrow.clockwise") { Task { await store.refresh(force: true) } }
                        }
                    }
                }
            }
            .projectsFolderPicker(isPresented: $choosingFolder, store: store)
            .task {
                await store.refresh()
                ProjectIndex.updateSpotlight(projects: allProjects)
            }
            .navigationDestination(item: Binding(get: { router.project.flatMap(project(at:)) }, set: { if $0 == nil { router.project = nil } })) {
                ProjectDetailView(project: $0, store: store)
            }
            .onReceive(NotificationCenter.default.publisher(for: SharedImports.didFile)) { _ in
                Task { await store.refresh(force: true) }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await store.refresh() } }
            }
    }

    private var allProjects: [Project] {
        guard case .loaded(let root) = store.state else { return [] }
        return root.projects + root.groups.flatMap(\.allProjects)
    }

    /// A project Spotlight or Shortcuts asked for, by its folder.
    private func project(at url: URL) -> Project? {
        allProjects.first { $0.url.standardizedFileURL.path(percentEncoded: false) == url.standardizedFileURL.path(percentEncoded: false) }
    }

    /// The list is on screen (not the reading, failed or empty state).
    private var showsList: Bool {
        guard case .loaded(let library) = store.state else { return false }
        return !library.isEmpty || store.isRefreshing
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
            ContentUnavailableView {
                Label("No projects yet", systemImage: "folder")
            } description: {
                Text(store.usesChosenFolder
                     ? "\(store.locationName) has no models or G-code."
                     : "Choose the folder where your models and G-code live, for example in iCloud Drive. Thingforge reads it and never moves or changes your files.")
            } actions: {
                Button(store.usesChosenFolder ? "Choose Another Folder…" : "Choose Folder…") { choosingFolder = true }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded(let library):
            Group {
                if query.isEmpty {
                    GroupList(group: library, isRoot: true, store: store)
                } else {
                    SearchResults(library: library, query: query, store: store)
                }
            }
            .searchable(text: $query, prompt: "Projects and files")
            .refreshable { await store.refresh(force: true) }
        }
    }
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

extension ProjectGroup {
    var isEmpty: Bool { groups.isEmpty && projects.isEmpty && files.isEmpty }
}

/// A group's folders, projects, and loose files. The root's loose files are "Unsorted".
private struct GroupList: View {
    let group: ProjectGroup
    let isRoot: Bool
    let store: ProjectsStore

    var body: some View {
        List {
            if !group.groups.isEmpty {
                Section("Folders") {
                    ForEach(group.groups) { sub in
                        NavigationLink {
                            GroupList(group: sub, isRoot: false, store: store)
                                .navigationTitle(sub.name)
                        } label: {
                            LabeledContent {
                                Text(sub.allProjects.count, format: .number)
                            } label: {
                                Label { Text(sub.name).lineLimit(2).truncationMode(.middle) } icon: { Image(systemName: "folder") }
                            }
                        }
                    }
                }
            }
            if !group.projects.isEmpty {
                Section("Projects") {
                    ForEach(group.projects) { project in
                        NavigationLink { ProjectDetailView(project: project, store: store) } label: { ProjectRow(project: project) }
                    }
                }
            }
            if !group.files.isEmpty {
                Section(isRoot ? "Unsorted" : "Loose files") {
                    ForEach(group.files) { FileRow(file: $0, store: store) }
                }
            }
            if isRoot { ReadingStatus(store: store) }
        }
    }
}

/// Under the root list: the folders still being read, or why the last read stopped short.
private struct ReadingStatus: View {
    let store: ProjectsStore

    var body: some View {
        if store.isRefreshing, !store.unreadFolders.isEmpty {
            Section {
                Label {
                    Text(store.unreadFolders.count == 1
                         ? "Reading \(store.unreadFolders[0])…"
                         : "Reading \(store.unreadFolders.count) more folders…")
                } icon: {
                    ProgressView()
                }
                .foregroundStyle(.secondary)
            }
        } else if let notice = store.notice {
            Section {
                Text(notice).font(.callout).foregroundStyle(.secondary)
                Button("Read Again", systemImage: "arrow.clockwise") { Task { await store.refresh(force: true) } }
            }
        }
    }
}

private struct SearchResults: View {
    let library: ProjectGroup
    let query: String
    let store: ProjectsStore

    var body: some View {
        let projects = (library.projects + library.groups.flatMap(\.allProjects))
            .filter { $0.name.localizedStandardContains(query) }
        let files = (library.files + library.groups.flatMap(\.allLooseFiles))
            .filter { $0.name.localizedStandardContains(query) }
        List {
            if !projects.isEmpty {
                Section("Projects") {
                    ForEach(projects) { project in
                        NavigationLink { ProjectDetailView(project: project, store: store) } label: { ProjectRow(project: project) }
                    }
                }
            }
            if !files.isEmpty {
                Section("Loose files") { ForEach(files) { FileRow(file: $0, store: store) } }
            }
        }
        .overlay {
            if projects.isEmpty && files.isEmpty { ContentUnavailableView.search(text: query) }
        }
    }
}

private struct ProjectRow: View {
    let project: Project

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(project.name).lineLimit(2).truncationMode(.middle)
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: project.isForgeProject ? "hammer" : "cube")
        }
    }

    private var summary: String {
        var parts: [String] = []
        if project.modelCount > 0 { parts.append(project.modelCount == 1 ? "1 model" : "\(project.modelCount) models") }
        if project.gcodeCount > 0 { parts.append("\(project.gcodeCount) G-code") }
        if let modified = project.modified { parts.append(modified.formatted(.relative(presentation: .named))) }
        return parts.joined(separator: " · ")
    }
}
