// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// One page of Library: a folder's items (the root's, a folder's or a kind across Library) as
/// icons, a list or columns, with the kind chips, search, Sort & View, select mode, Get Info and
/// Print…. A tap opens a folder's or a project's page and looks at a file (`LibraryItemActions`).
struct LibraryBrowserView: View {
    let library: ProjectGroup
    /// What Show Everything Inside is remembered by: the folder's path.
    let key: String
    let title: Text
    /// What Search All of Library searches, from a page below the root.
    var wholeLibrary: ProjectGroup?
    /// A kind's page: everything of that kind, with no chips or scopes.
    var fixedScope: LibraryScope?
    var labels = LibraryLabels()
    /// The tab's root: Select leading, + and Settings, Continue on top.
    var root: LibraryRootActions?
    /// Continue on top of the root; a sidebar row's root has none.
    var showsContinue = true
    let keptPlates: KeptPlates
    let printers: PrinterLibrary
    @Binding var path: NavigationPath
    /// Get Info's item, shown in the stack's inspector.
    @Binding var info: LibraryItem?
    let zoom: Namespace.ID

    @AppStorage("library.sort") private var sort = LibrarySort.name
    @AppStorage("library.layout") private var layout = LibraryLayout.grid
    @AppStorage("library.groupByProject") private var groupsByProject = true
    @AppStorage("library.foldersFirst") private var foldersFirst = true
    @AppStorage("library.showEverything") private var showEverything = ""
    @State private var showsEverythingHere = false
    @State private var query = ""
    @State private var scope = LibraryScope.all
    @State private var searching = false
    @State private var searchesWholeLibrary = false
    @State private var isSelecting = false
    @State private var selection: Set<URL> = []
    @State private var printing: ProjectFile?
    @State private var viewing: ProjectFile?
    @State private var printAfterViewing: ProjectFile?
    @State private var opener = LibraryOpener()
    @Environment(ProjectsStore.self) private var store
    @Environment(LibraryDetails.self) private var details
    @Environment(AppRouter.self) private var router
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let contents = contents
        let items = contents.items
        content(contents, items: items)
            // On the scroll view itself: applied outside the sticky bar, the refresh control
            // offsets the scroll view and leaves the chips partway down the page (iOS 27.2).
            .refreshable { await store.refresh(force: true) }
            .stickyBar {
                if fixedScope == nil, !searching, !isSelecting, !library.isEmpty {
                    LibraryKindMenuView(scope: $scope)
                }
            }
            .searchable(text: $query, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .automatic),
                        prompt: Text(searchPrompt))
            .modifier(LibrarySearchScopes(scope: $scope, shows: fixedScope == nil))
            .toolbar { toolbar(contents) }
            .librarySelectMode($isSelecting, selected: selection.count, total: items.count, title: title,
                               selectPlacement: root == nil ? .topBarTrailing : .topBarLeading,
                               selectAll: { selection = Set(items.map(\.id)) }, deselectAll: { selection = [] }) {
                LibrarySelectionActionsView(selected: items.filter { selection.contains($0.id) }, store: store) { showInFiles($0) }
            }
            .navigationSubtitle(subtitle(contents, shown: items.count))
            .onChange(of: isSelecting) { _, selecting in if !selecting { selection = [] } }
            .onChange(of: searching) { _, now in if !now { searchesWholeLibrary = false } }
            .onChange(of: showEverything, initial: true) { _, keys in
                showsEverythingHere = keys.split(separator: "\n").contains(Substring(key))
            }
            .onChange(of: showsEverythingHere) { _, on in
                var keys = Set(showEverything.split(separator: "\n").map(String.init))
                if on { keys.insert(key) } else { keys.remove(key) }
                let joined = keys.sorted().joined(separator: "\n")
                if joined != showEverything { showEverything = joined }
            }
            .sheet(item: $printing) { file in
                LibraryPrintSheetView(file: file, name: store.leavingName(of: file.url), location: store.location(of: file.url), printers: printers)
            }
            .fullScreenCover(item: $viewing, onDismiss: printAfterLooking) { file in
                ModelViewerCoverView(file: file, projects: store, print: { printAfterViewing = file })
                    .zoomTransition(from: file.url, in: zoom)
            }
            .libraryOpening(opener)
            .task(id: library.allProjects.map(\.id)) {
                await details.load(library.allProjects, location: store.location(of:))
            }
    }

    // MARK: What shows

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private var contents: LibraryContents {
        let base = searchesWholeLibrary && !trimmedQuery.isEmpty ? (wholeLibrary ?? library) : library
        return LibraryContents(library: base, scope: fixedScope ?? scope, query: query, sort: sort, groupsByProject: groupsByProject,
                               details: details.details, flattens: fixedScope != nil || showsEverythingHere, foldersFirst: foldersFirst)
    }

    /// Columns only where there's room for them: as a list on a phone, at accessibility sizes
    /// and while selecting.
    private var effectiveLayout: LibraryLayout {
        guard layout == .columns else { return layout }
        return sizeClass == .regular && !typeSize.isAccessibilitySize && !isSelecting ? .columns : .list
    }

    private var searchPrompt: LocalizedStringResource {
        if let fixedScope { return "Search \(String(localized: fixedScope.libraryTitle))" }
        return root == nil ? "Search This Folder" : "Search Library"
    }

    /// "12 items", or "3 of 12 items" while a kind or a search narrows them (Journal's count).
    private func subtitle(_ contents: LibraryContents, shown: Int) -> Text {
        let narrowed = (fixedScope == nil && scope != .all) || !trimmedQuery.isEmpty
        guard narrowed else { return shown == 1 ? Text("1 item") : Text("\(shown) items") }
        var all = contents
        all.query = ""
        all.scope = fixedScope ?? .all
        if fixedScope == nil { all.flattens = showsEverythingHere }
        return Text("\(shown) of \(all.items.count) items")
    }

    private var itemContext: LibraryItemContext {
        LibraryItemContext(store: store, details: details.details, labels: labels, opening: opener.opening) { action, item in
            perform(action, on: item)
        }
    }

    @ViewBuilder private func content(_ contents: LibraryContents, items: [LibraryItem]) -> some View {
        let sections = LibraryBrowserSection.sections(of: items, splits: !contents.isFlat && foldersFirst)
        if items.isEmpty {
            nothingHere
        } else if effectiveLayout == .columns, !contents.isFlat {
            LibraryColumnsView(root: library, context: itemContext, printers: printers) { group in
                LibraryContents(library: group, sort: sort, details: details.details, flattens: false, foldersFirst: foldersFirst).items
            }
        } else if effectiveLayout == .list {
            LibraryListView(sections: sections, context: itemContext, isSelecting: isSelecting, selection: $selection) {
                header
            } footer: {
                footer
            }
        } else {
            LibraryGridView(sections: sections, context: itemContext, isSelecting: isSelecting, selection: $selection, zoom: zoom) {
                header
            } footer: {
                footer
            }
        }
    }

    @ViewBuilder private var header: some View {
        if root != nil, showsContinue, trimmedQuery.isEmpty, !isSelecting {
            LibraryContinueCardView(store: keptPlates)
        }
    }

    @ViewBuilder private var footer: some View {
        if !isSelecting {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                if !trimmedQuery.isEmpty { searchFooter }
                LibraryReadingStatusView(store: store)
            }
        }
    }

    private var searchFooter: some View {
        LibrarySearchFooterView(searchAllOfLibrary: wholeLibrary != nil && !searchesWholeLibrary ? { searchesWholeLibrary = true } : nil,
                                searchEverywhere: { router.searchQuery = trimmedQuery })
    }

    @ViewBuilder private var nothingHere: some View {
        if !trimmedQuery.isEmpty {
            VStack(spacing: Tokens.Spacing.l) {
                ContentUnavailableView.search(text: trimmedQuery)
                searchFooter.padding(.horizontal)
            }
        } else if let fixedScope {
            ContentUnavailableView {
                Label { Text(fixedScope.emptyTitle) } icon: { Image(systemName: fixedScope.systemImage) }
            }
        } else if scope != .all {
            FilteredEmptyState(title: Text(scope.emptyTitle), filters: [Text(scope.libraryTitle)], clearTitle: Text("Show All")) {
                scope = .all
            }
        } else {
            ContentUnavailableView {
                Label("Nothing Here Yet", systemImage: "folder")
            }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private func toolbar(_ contents: LibraryContents) -> some ToolbarContent {
        if !isSelecting {
            if let root {
                LibraryRootToolbar(actions: root) { viewOptions(contents) }
            } else {
                ToolbarItem(placement: .topBarTrailing) { viewOptions(contents) }
            }
        }
    }

    private func viewOptions(_ contents: LibraryContents) -> some View {
        LibraryViewOptionsMenuView(layout: $layout, sort: $sort, foldersFirst: $foldersFirst, groupsByProject: $groupsByProject,
                                   showsEverything: fixedScope == nil ? $showsEverythingHere : nil,
                                   isFlat: contents.isFlat, offersColumns: sizeClass == .regular && !typeSize.isAccessibilitySize)
    }

    // MARK: Actions

    private func perform(_ action: LibraryItemAction, on item: LibraryItem) {
        switch action {
        case .page(let page):
            path.append(page)
        case .modelPage(let file):
            path.append(ModelPageRoute.file(file))
        case .viewIn3D(let file):
            if file.opensOnPlate {
                viewing = file
            } else {
                opener.open(file, title: item.project?.name, store: store, workspace: openWorkspace, router: router)
            }
        case .printOnPlate(let models):
            if let model = models.first {
                opener.open(model, title: item.project?.name, store: store, workspace: openWorkspace, router: router)
            }
        case .printSheet(let file):
            printing = file
        case .share:
            break
        case .getInfo:
            info = item
        case .showInFiles(let url):
            showInFiles(url)
        case .showProject(let url):
            path.append(LibraryPage.project(url))
        }
    }

    private func showInFiles(_ url: URL) {
        if let files = FilesApp.url(showing: url) { openURL(files) }
    }

    /// Print… from the 3D cover, once it has closed.
    private func printAfterLooking() {
        guard let file = printAfterViewing else { return }
        printAfterViewing = nil
        opener.open(file, store: store, workspace: openWorkspace, router: router)
    }
}
