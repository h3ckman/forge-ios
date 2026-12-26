// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import CatalogKitApple
import PrinterKit
import ProjectFormat
import ProjectStore
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// The rebuilt Library, one picture per core view for the overhaul's Phase 2 review
/// (`docs/ui/screens.md`, L1 and L2; forge#212): the root in Icons, in List at accessibility
/// text and on iPad with the sidebar, a folder page, a project page, Get Info, the print sheet
/// and Plates in Progress. The root and the project are demo mode's samples, written with a
/// fixed date; the folder is the previews' made-up tree. Thumbnails draw as placeholders.
/// References are `Snapshots/overhaul-library-*.png`.
@Suite("Overhaul Library snapshots", .serialized) @MainActor
struct OverhaulLibrarySnapshotTests {
    /// When the samples were written: a fixed date, so the pictures don't change with the day.
    nonisolated static let written = Date(timeIntervalSinceReferenceDate: 787_000_000)
    /// Library's view settings, cleared before and after.
    static let settings = ["library.sort", "library.layout", "library.groupByProject", "library.foldersFirst", "library.showEverything"]

    /// Library showing the samples, with the view settings at their defaults.
    static func samples() async throws -> ProjectsStore {
        for key in Self.settings { UserDefaults.standard.removeObject(forKey: key) }
        try DemoContent.write(now: written, fresh: true)
        let store = ProjectsStore.shared
        store.showSamples(true)
        await store.refresh(force: true)
        for _ in 0..<100 where store.isRefreshing || store.state == .loading { try await Task.sleep(for: .milliseconds(100)) }
        guard case .loaded(let library) = store.state else { throw CancellationError() }
        await LibraryDetails.shared.load(library.allProjects, location: store.location(of:))
        return store
    }

    private func snapshot(_ view: some View, _ layout: Snapshot.Layout, _ name: String, frames: Int = 0) async throws {
        defer {
            ProjectsStore.shared.showSamples(false)
            for key in Self.settings { UserDefaults.standard.removeObject(forKey: key) }
        }
        var drawn = 0
        let view = view
            .environment(\.drawsLibraryThumbnails, false)
            .environment(\.locale, Locale(identifier: "en_US"))
            .environment(\.timeZone, TimeZone(identifier: "America/New_York")!)
            .appStores()
        let image = try await AppSnapshot.render(view, in: layout) {
            drawn += 1
            return drawn > frames
        }
        try AppSnapshot.assert(image, named: "overhaul-library-\(name)-\(layout.name)")
    }

    private func sampleLibrary() async throws -> ProjectGroup {
        let store = try await Self.samples()
        guard case .loaded(let library) = store.state else { throw CancellationError() }
        return library
    }

    private func vase() async throws -> Project {
        try #require(try await sampleLibrary().allProjects.first { $0.name == "Twisted Vase" })
    }

    private func root() -> LibraryView {
        LibraryView(keptPlates: KeptPlates.preview(), discover: DiscoverModel(savedFile: nil, projects: { [] }),
                    sites: DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                         defaults: UserDefaults(suiteName: "overhaul-library-sites") ?? .standard),
                    printers: PrinterLibrary(records: []))
    }

    // MARK: L1: the root

    @Test("The root in Icons")
    func rootIcons() async throws {
        _ = try await sampleLibrary()
        UserDefaults.standard.set(LibraryLayout.grid.rawValue, forKey: "library.layout")
        try await snapshot(root(), .compact, "root-icons")
    }

    @Test("The root in List, at accessibility text")
    func rootList() async throws {
        _ = try await sampleLibrary()
        UserDefaults.standard.set(LibraryLayout.list.rawValue, forKey: "library.layout")
        try await snapshot(root(), .compactAX, "root-list")
    }

    /// `LibraryColumnsTests`' made-up projects: their names must not show through the chips' row.
    @Test("Columns, with a later one scrolled under the chips")
    func columnsScrolled() async throws {
        let image = try await ColumnsPage.render { lists in _ = try await ColumnsPage.scrollUnderTheChips(lists[1]) }
        try AppSnapshot.assert(image, named: "overhaul-library-columns-scrolled-expanded")
    }

    /// The iPad's sidebar needs an iPad test host: an iPhone's regular-width bar is still a bottom
    /// bar (`TabBarSnapshotTests`). Recorded on the iPad Pro 13-inch simulator.
    @Test("The root on iPad, with the sidebar",
          .enabled("The sidebar draws only on an iPad") { await MainActor.run { UIDevice.current.userInterfaceIdiom == .pad } })
    func rootSidebar() async throws {
        _ = try await sampleLibrary()
        defer { AppRouter.shared.tab = .discover }
        AppRouter.shared.tab = .projects
        let view = RootView(library: PrinterLibrary(records: []),
                            folders: [SidebarFolder(id: SidebarFolder.appFolderID, name: "Thingforge", isSaveLocation: true)],
                            showsWelcome: false)
            .environment(PrinterStore())
        try await snapshot(view, .large, "root-sidebar", frames: 20)
    }

    // MARK: L2: the pages

    @Test("A folder page")
    func folder() async throws {
        UserDefaults.standard.set(LibraryLayout.grid.rawValue, forKey: "library.layout")
        try await snapshot(FolderPage(), .compact, "folder")
    }

    @Test("A project page")
    func project() async throws {
        let vase = try await vase()
        try await snapshot(ProjectPage(project: vase), .compact, "project")
    }

    /// A draft saved from Create: two photos and three sizes, no model (forge-ios#473).
    @Test("A saved draft's page, with Continue", arguments: [Snapshot.Layout.compact, .compactDark, .compactAX, .expanded, .expandedDark])
    func draft(_ layout: Snapshot.Layout) async throws {
        try await snapshotDraft(layout, "draft")
    }

    @Test("Continue, asking about the draft in Create", arguments: [Snapshot.Layout.compact, .compactDark, .compactAX, .expanded, .expandedDark])
    func draftDialog(_ layout: Snapshot.Layout) async throws {
        let opener = LibraryDraftOpener()
        opener.asksAboutDraft = true
        try await snapshotDraft(layout, "draft-dialog", opener: opener)
    }

    private func snapshotDraft(_ layout: Snapshot.Layout, _ name: String, opener: LibraryDraftOpener = LibraryDraftOpener()) async throws {
        var record = SavedDraftProject.record
        record.description = "A hook for the rail in the hall"
        let draft = try SavedDraftProject(record)
        defer { draft.remove() }
        let project = Project(url: draft.project, name: "A hook for the rail in the hall", files: [], isForgeProject: true)
        await LibraryDetails.shared.load([project]) { _ in draft.location }
        try await snapshot(ProjectPage(project: project, draftOpener: opener), layout, name)
    }

    @Test("Get Info")
    func getInfo() async throws {
        let vase = try await vase()
        let view = LibraryInfoPageView(item: .project(vase), store: .shared, printers: PrinterLibrary(records: [])) {}
        try await snapshot(view, .compact, "info", frames: 10)
    }

    @Test("The print sheet")
    func printSheet() async throws {
        let vase = try await vase()
        let gcode = try #require(vase.files.first { $0.kind == .gcode })
        // The Ender's name and look on demo mode's simulated printer, connected before the
        // sheet draws, so the picture never depends on a printer on the network.
        var ender = PrinterRecord.previewEnder
        ender.connection = .init(connector: .demo, address: "")
        let store = PrinterStore()
        store.connect(to: ender)
        for _ in 0..<100 where store.link != .connected {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(store.link == .connected)
        let view = Color.clear.sheet(isPresented: .constant(true)) {
            LibraryPrintSheetView(file: gcode, name: gcode.name, location: ProjectsStore.shared.saveLocation,
                                  printers: PrinterLibrary(records: [ender]), store: store)
        }
        try await snapshot(view, .compact, "print-sheet")
    }

    @Test("Plates in Progress")
    func platesInProgress() async throws {
        try await snapshot(LibraryPlatesInProgressView(store: KeptPlates.preview()), .compact, "plates-in-progress")
    }
}

/// The previews' made-up folder as a pushed page, with its path as the title menu.
private struct FolderPage: View {
    @State private var path = NavigationPath()
    @State private var info: Forge.LibraryItem?
    @Namespace private var zoom

    var body: some View {
        let group = LibraryPreviewSample.tree
        NavigationStack(path: $path) {
            LibraryBrowserView(library: group, key: "overhaul-folder", title: Text(verbatim: group.name),
                               keptPlates: KeptPlates.preview(), printers: PrinterLibrary(records: []), path: $path, info: $info,
                               zoom: zoom)
                .toolbarTitleMenu {
                    LibraryPathMenuView(group: group, name: group.name, store: .shared, path: $path) {}
                }
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct ProjectPage: View {
    let project: Project
    var draftOpener = LibraryDraftOpener()
    @State private var path = NavigationPath()
    @State private var info: Forge.LibraryItem?

    var body: some View {
        NavigationStack(path: $path) {
            LibraryProjectPageView(project: project, store: .shared, printers: PrinterLibrary(records: []), path: $path, info: $info,
                                   draftOpener: draftOpener)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
