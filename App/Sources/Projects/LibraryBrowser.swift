// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ProjectFormat
import ProjectStore

/// Names and second lines for the folders at Library's root (its locations): as Files names
/// them, with where they are and whether new projects save there.
struct LibraryLabels {
    var names: [URL: String] = [:]
    var details: [URL: String] = [:]
}

/// One folder of Library as the Files app shows one (forge-ios#211): its folders, projects and
/// loose files as icons, a list or columns, with today's thumbnails. A tap opens: a folder or a
/// project pushes its page, a file opens in its 3D view. *Show Everything Inside* flattens the
/// folder into one grid; a search or a kind does the same for what matches. Get Info from the
/// context menu, a swipe or ⓘ, in an inspector (a sheet on compact widths).
struct LibraryBrowser: View {
    let library: ProjectGroup
    /// What *Show Everything Inside* is remembered by: the folder's path.
    let key: String
    /// What *Search all of Library* searches, from a folder below the root.
    var wholeLibrary: ProjectGroup?
    /// A kind from the iPad sidebar: everything of that kind, flattened, with no scopes.
    var fixedScope: LibraryScope?
    var labels = LibraryLabels()
    var showsContinue = false
    let store: ProjectsStore
    @Binding var path: [LibraryPage]

    @AppStorage("library.sort") private var sort = LibrarySort.name
    @AppStorage("library.layout") private var layout = LibraryLayout.grid
    @AppStorage("library.groupByProject") private var groupsByProject = true
    @AppStorage("library.foldersFirst") private var foldersFirst = true
    @AppStorage("library.showEverything") private var showEverything = ""
    @State private var query = ""
    @State private var scope = LibraryScope.all
    @State private var searching = false
    @State private var searchesWholeLibrary = false
    @State private var info: LibraryItem?
    @State private var printing: ProjectFile?
    @State private var opener = LibraryOpener()
    @Environment(LibraryDetails.self) private var details
    @State private var width: CGFloat = 0
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL
    /// The accent in use; swipe actions take no tint of their own.
    @Environment(\.tintColor) private var tintColor
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        content
            .searchable(text: $query, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: fixedScope == nil ? "Search this folder" : "Search")
            .modifier(KindScopes(scope: $scope, shows: fixedScope == nil))
            .onChange(of: searching) { _, now in
                if !now { searchesWholeLibrary = false }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    LibraryViewMenu(layout: $layout, sort: $sort, foldersFirst: $foldersFirst, groupsByProject: $groupsByProject,
                                    showsEverything: fixedScope == nil ? showsEverythingBinding : nil,
                                    isFlat: contents.isFlat, offersColumns: sizeClass == .regular)
                }
            }
            .inspector(isPresented: Binding(get: { info != nil }, set: { if !$0 { info = nil } })) {
                if let info {
                    NavigationStack {
                        LibraryInfoView(item: info, store: store, opener: opener, name: labels.names[info.id]) { self.info = nil }
                    }
                    .inspectorColumnWidth(min: 300, ideal: 340, max: 420)
                    .presentationDetents([.medium, .large])
                }
            }
            .sheet(item: $printing) { file in
                NavigationStack { PrintAgainView(file: file, location: store.location(of: file.url)) }
            }
            .libraryOpening(opener)
            .task(id: library.allProjects.map(\.id)) {
                await details.load(library.allProjects, location: store.location(of:))
            }
            .refreshable { await store.refresh(force: true) }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }

    // MARK: What shows

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private var showsEverything: Bool {
        fixedScope != nil || showEverything.split(separator: "\n").contains(Substring(key))
    }

    private var showsEverythingBinding: Binding<Bool> {
        Binding(get: { showsEverything }, set: { on in
            var keys = Set(showEverything.split(separator: "\n").map(String.init))
            if on { keys.insert(key) } else { keys.remove(key) }
            showEverything = keys.sorted().joined(separator: "\n")
        })
    }

    private var contents: LibraryContents {
        let base = searchesWholeLibrary && !trimmedQuery.isEmpty ? (wholeLibrary ?? library) : library
        return LibraryContents(library: base, scope: fixedScope ?? scope, query: query, sort: sort, groupsByProject: groupsByProject,
                               details: details.details, flattens: showsEverything, foldersFirst: foldersFirst)
    }

    /// Columns only where there's room for them; on a phone they show as a list.
    private var effectiveLayout: LibraryLayout {
        layout == .columns && sizeClass != .regular ? .list : layout
    }

    @ViewBuilder private var content: some View {
        let contents = contents
        let items = contents.items
        if effectiveLayout == .columns, !contents.isFlat {
            LibraryColumns(root: library, labels: labels, store: store, details: details.details, opener: opener,
                           arrange: { arranged($0) }, menu: { menu(for: $0) })
        } else if effectiveLayout == .list {
            List {
                if showsContinue, trimmedQuery.isEmpty {
                    ContinueSection().listRowSeparator(.hidden)
                }
                if showsKindPicker { kindPicker.listRowSeparator(.hidden) }
                if items.isEmpty {
                    nothingHere(contents).listRowSeparator(.hidden)
                }
                ForEach(items) { item in
                    LibraryRow(item: item, store: store, details: projectDetails(item), name: labels.names[item.id],
                               detail: labels.details[item.id], isOpening: opener.opening == item.id,
                               open: { activate(item) }, getInfo: { info = item })
                        .contextMenu { menu(for: item) }
                        .swipeActions(edge: .trailing) {
                            Button("Get Info", systemImage: "info.circle") { info = item }.tint(tintColor)
                        }
                }
                footer.listRowSeparator(.hidden)
            }
            .listStyle(.plain)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    if showsContinue, trimmedQuery.isEmpty { ContinueSection() }
                    if showsKindPicker { kindPicker }
                    if items.isEmpty {
                        nothingHere(contents)
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m, alignment: .top), count: gridColumns),
                                  spacing: Tokens.Spacing.l) {
                            ForEach(items) { item in
                                Button { activate(item) } label: {
                                    LibraryCard(item: item, store: store, details: projectDetails(item), name: labels.names[item.id],
                                                detail: labels.details[item.id], isOpening: opener.opening == item.id)
                                }
                                .buttonStyle(.plain)
                                .contextMenu { menu(for: item) }
                            }
                        }
                    }
                    footer
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.xl)
            }
        }
    }

    /// All · Models · Prints · Captures, always in view as before #212 (forge-ios#227); while
    /// searching the same choice shows as the search's scopes instead.
    private var showsKindPicker: Bool { fixedScope == nil && !searching }

    private var kindPicker: some View {
        Picker("Show", selection: $scope) {
            ForEach(LibraryScope.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
    }

    /// A folder's own items, arranged by the View menu, for the columns.
    private func arranged(_ group: ProjectGroup) -> [LibraryItem] {
        LibraryContents(library: group, sort: sort, details: details.details, flattens: false, foldersFirst: foldersFirst).items
    }

    @ViewBuilder private var footer: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if !trimmedQuery.isEmpty {
                if wholeLibrary != nil, !searchesWholeLibrary {
                    Button { searchesWholeLibrary = true } label: {
                        Label("Search all of Library for “\(trimmedQuery)”", systemImage: "books.vertical")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Button { AppRouter.shared.searchQuery = trimmedQuery } label: {
                    Label("Search everywhere for “\(trimmedQuery)”", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ReadingStatus(store: store)
        }
        .padding(.vertical, Tokens.Spacing.s)
    }

    private func projectDetails(_ item: LibraryItem) -> ProjectDetails? {
        item.project.flatMap { details.details[$0.url] }
    }

    /// Two columns on a phone (one at the largest text sizes), three or more on an iPad.
    private var gridColumns: Int {
        if width < WorkspaceLayout.mediumMinWidth { return typeSize.isAccessibilitySize ? 1 : 2 }
        let minimum: CGFloat = typeSize.isAccessibilitySize ? 300 : 210
        return max(3, Int((width - 2 * Tokens.Spacing.l) / minimum))
    }

    @ViewBuilder private func nothingHere(_ contents: LibraryContents) -> some View {
        if !trimmedQuery.isEmpty {
            ContentUnavailableView.search(text: trimmedQuery)
        } else {
            ContentUnavailableView {
                Label(emptyTitle, systemImage: "folder")
            } description: {
                Text("Nothing here yet.")
            }
        }
    }

    private var emptyTitle: LocalizedStringKey {
        switch fixedScope ?? scope {
        case .all: "No models or prints"
        case .models: "No models"
        case .prints: "No prints"
        case .captures: "No captures"
        }
    }

    // MARK: Actions

    /// A tap: folders open their page; a project that is one file opens it, as a file does
    /// (forge-ios#227), and other projects open their page; files open in 3D, or Get Info when
    /// there's no 3D view for them.
    private func activate(_ item: LibraryItem) {
        switch item {
        case .folder(let group): path.append(.folder(group.url))
        case .project(let project):
            if let file = item.soleFile(details: projectDetails(item)) {
                opener.open(file, title: project.name, store: store, workspace: openWorkspace)
            } else {
                path.append(.project(project.url))
            }
        case .file(let file, let project):
            if file.opensIn3D {
                opener.open(file, title: project?.name, store: store, workspace: openWorkspace)
            } else {
                info = item
            }
        }
    }

    @ViewBuilder private func menu(for item: LibraryItem) -> some View {
        LibraryItemMenu(item: item, open: { activate(item) }, getInfo: { info = item },
                        printAgain: { printing = $0 },
                        showProject: item.soleFile(details: projectDetails(item)) == nil ? nil : {
                            if case .project(let project) = item { path.append(.project(project.url)) }
                        })
    }
}

/// An item's context menu: Open, Print Again for G-code, Get Info, Show in Files. Nothing that
/// renames, moves or deletes (forge D-12).
struct LibraryItemMenu: View {
    let item: LibraryItem
    let open: () -> Void
    let getInfo: () -> Void
    let printAgain: (ProjectFile) -> Void
    /// The project's page, for a project that opens as its one file.
    var showProject: (() -> Void)?
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch item {
        case .folder:
            Button("Open", systemImage: "folder", action: open)
        case .project:
            Button("Open", systemImage: "folder", action: open)
            if let showProject { Button("Show Project", systemImage: "folder", action: showProject) }
        case .file(let file, _):
            if file.opensIn3D { Button("Open", systemImage: file.kind == .gcode ? "square.stack.3d.up" : "cube", action: open) }
            if file.kind == .gcode { Button("Print Again", systemImage: "arrow.clockwise") { printAgain(file) } }
        }
        Button("Get Info", systemImage: "info.circle", action: getInfo)
        if let url = FilesApp.url(showing: item.folderURL) {
            Button("Show in Files", systemImage: "folder.badge.gearshape") { openURL(url) }
        }
    }
}

extension LibraryItem {
    /// The folder Files opens for *Show in Files*: the folder or project itself, or a file's folder.
    var folderURL: URL {
        switch self {
        case .folder(let group): group.url
        case .project(let project): project.url
        case .file(let file, _): file.url.deletingLastPathComponent()
        }
    }
}

/// The kinds as search scopes (HIG audit, `docs/reports/2026-12-12-hig-audit.md`), shown while
/// searching; not on a sidebar kind, which is one already.
private struct KindScopes: ViewModifier {
    @Binding var scope: LibraryScope
    let shows: Bool

    func body(content: Content) -> some View {
        if shows {
            content.searchScopes($scope) {
                ForEach(LibraryScope.allCases) { Text($0.title).tag($0) }
            }
        } else {
            content
        }
    }
}

/// The View menu (Files' view options): Icons, List or Columns; sort; Folders First; *Show
/// Everything Inside*; *Group by Project* when everything inside shows.
struct LibraryViewMenu: View {
    @Binding var layout: LibraryLayout
    @Binding var sort: LibrarySort
    @Binding var foldersFirst: Bool
    @Binding var groupsByProject: Bool
    var showsEverything: Binding<Bool>?
    var isFlat: Bool
    var offersColumns: Bool

    var body: some View {
        Menu("View Options", systemImage: "ellipsis.circle") {
            LibraryViewMenuItems(layout: $layout, sort: $sort, foldersFirst: $foldersFirst, groupsByProject: $groupsByProject,
                                 showsEverything: showsEverything, isFlat: isFlat, offersColumns: offersColumns)
        }
    }
}

struct LibraryViewMenuItems: View {
    @Binding var layout: LibraryLayout
    @Binding var sort: LibrarySort
    @Binding var foldersFirst: Bool
    @Binding var groupsByProject: Bool
    var showsEverything: Binding<Bool>?
    var isFlat: Bool
    var offersColumns: Bool

    var body: some View {
        Picker("View As", selection: $layout) {
            ForEach(LibraryLayout.allCases.filter { offersColumns || $0 != .columns }) { option in
                Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }.tag(option)
            }
        }
        .pickerStyle(.inline)
        Picker("Sort By", selection: $sort) {
            ForEach(LibrarySort.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.inline)
        Section {
            if !isFlat { Toggle("Folders First", isOn: $foldersFirst) }
            if let showsEverything { Toggle("Show Everything Inside", systemImage: "square.grid.3x3", isOn: showsEverything) }
            if isFlat { Toggle("Group by Project", isOn: $groupsByProject) }
        }
    }
}
