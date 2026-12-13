// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import PrinterKit
import ProjectFormat
import SwiftUI
import Testing
import TipKit
@testable import Forge

/// Search's Browse page and results (forge D-33 update; round 3, Flow 3) at every layout class,
/// with accessibility text and in dark mode. Pictures stay placeholders and the printer is a
/// stand-in, so nothing depends on the network. References are `Snapshots/search-*.png`.
@Suite("Search snapshots", .serialized) @MainActor
struct SearchSnapshotTests {
    typealias Case = DiscoverSnapshotTests.Case

    static let printer = SearchBrowseState.Printer(
        name: "Ender 3", capabilities: [.fileUploading, .macroRunning, .jobHistory],
        files: { [RemoteFile(path: "Calibration Cube.gcode", size: 310_000), RemoteFile(path: "Desk Gear.gcode", size: 820_000)] })

    static func state(signedIn: Bool = true) -> SearchBrowseState {
        SearchBrowseState(
            sites: [.init(id: "myminifactory", name: "MyMiniFactory", signedIn: signedIn),
                    .init(id: "thingiverse", name: "Thingiverse", signedIn: false)],
            library: LibraryCounts(models: 12, prints: 31, captures: 4, folders: 2),
            printer: printer)
    }

    static func guides() -> AppGuides {
        AppGuides(content: .bundled(), defaults: UserDefaults(suiteName: "forge.search-tests.\(UUID().uuidString)")!)
    }

    private func model() async -> DiscoverModel {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.loadsImages = false
        await model.load()
        return model
    }

    private func snapshot(_ view: some View, _ c: Case, _ name: String) async throws {
        let view = view
            .environment(\.appGuides, Self.guides())
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular, dark: c.dark)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "search-\(name)-\(c.name)")
    }

    @Test("Browse, before typing", arguments: DiscoverSnapshotTests.cases)
    func browse(_ c: Case) async throws {
        let model = await model()
        let view = NavigationStack {
            SearchView(model: model, router: AppRouter(), browseState: Self.state()).navigationTitle("Search")
        }
        try await snapshot(view, c, "browse")
    }

    @Test("Browse, scrolled to the end", arguments: [DiscoverSnapshotTests.cases[0], DiscoverSnapshotTests.cases[4]])
    func browseScrolled(_ c: Case) async throws {
        let model = await model()
        let view = NavigationStack {
            SearchView(model: model, router: AppRouter(), browseState: Self.state()).navigationTitle("Search")
        }
        .defaultScrollAnchor(.bottom)
        try await snapshot(view, c, "browse-scrolled")
    }

    @Test("Browse with the sign-in card and no printer", arguments: [DiscoverSnapshotTests.cases[0], DiscoverSnapshotTests.cases[2]])
    func browseBare(_ c: Case) async throws {
        // The sign-in card shows: every tip whose rule holds is shown, as in other tip snapshots.
        Tips.showAllTipsForTesting()
        let model = await model()
        var state = Self.state(signedIn: false)
        state.printer = nil
        let view = NavigationStack {
            SearchView(model: model, router: AppRouter(), browseState: state).navigationTitle("Search")
        }
        // On a fresh device TipKit fades the card in on its first showing; let that pass.
        _ = try await WorkspaceSnapshotTests.render(view.environment(\.appGuides, Self.guides()), size: c.size, regular: c.regular)
        try await snapshot(view, c, "browse-bare")
    }

    /// Results for a query another tab sent: catalogue sources, then the printer's files and help.
    @Test("Results", arguments: DiscoverSnapshotTests.cases)
    func results(_ c: Case) async throws {
        let model = await model()
        // Ask once before rendering, so the first case doesn't race the sources' first answer.
        for await _ in model.catalog.search.stream(CatalogQuery(text: "cube", pageSize: SearchView.perSource + 1)) {}
        let router = AppRouter()
        router.search("cube")
        let view = NavigationStack {
            SearchView(model: model, router: router, browseState: Self.state()).navigationTitle("Search")
        }
        try await snapshot(view, c, "results")
        #expect(router.searchQuery == nil)
    }
}

@Suite("Search") @MainActor
struct SearchTests {
    /// Another tab's *Search everywhere for "…"* switches to Search, and Search takes the
    /// query once.
    @Test func searchQueryFillsTheFieldOnce() {
        let router = AppRouter()
        router.search("hook")
        #expect(router.tab == .search)
        #expect(SearchView.takeQuery(from: router) == "hook")
        #expect(router.searchQuery == nil)
        #expect(SearchView.takeQuery(from: router) == nil)
    }

    /// The field shows the query after the view takes it: the rendered page is the results, not
    /// Browse, and the router is cleared.
    @Test func searchViewTakesTheRoutersQuery() async throws {
        let router = AppRouter()
        router.search("cube")
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.loadsImages = false
        let view = NavigationStack { SearchView(model: model, router: router, browseState: SearchBrowseState()) }
        _ = try await WorkspaceSnapshotTests.render(view, size: CGSize(width: 393, height: 852), regular: false)
        #expect(router.searchQuery == nil)
    }

    @Test func theSignInCardWaitsForASiteToOffer() {
        #expect(!SearchBrowseState().needsSignIn)
        #expect(SearchSnapshotTests.state(signedIn: false).needsSignIn)
        #expect(!SearchSnapshotTests.state(signedIn: true).needsSignIn)
    }

    @Test func printerRowsFollowItsCapabilities() {
        var printer = SearchBrowseState.Printer(name: "Voron")
        #expect(printer.offers(.macroRunning))
        printer.capabilities = [.fileUploading]
        #expect(printer.offers(.fileUploading))
        #expect(!printer.offers(.macroRunning))
        #expect(!printer.offers(.jobHistory))
    }

    @Test func libraryCountsModelsPrintsAndCaptures() {
        func file(_ name: String, _ kind: ProjectFile.Kind, in folder: String = "") -> ProjectFile {
            ProjectFile(url: URL(fileURLWithPath: "/lib/p/\(folder)/\(name)"), kind: kind, folder: folder, size: nil, modified: nil)
        }
        let project = Project(url: URL(fileURLWithPath: "/lib/p"), name: "p", files: [
            file("a.stl", .model), file("a.gcode", .gcode, in: "v1"),
            file("scan.stl", .model, in: "captures/2026-12-10T1532"), file("scan-big.stl", .model, in: "captures/2026-12-10T1532"),
            file("box.stl", .model, in: "captures/2026-12-11T0900/sizes"),
        ], isForgeProject: true)
        let library = ProjectGroup(url: URL(fileURLWithPath: "/lib"), name: "lib", groups: [], projects: [project],
                                   files: [file("loose.gcode", .gcode)])
        let counts = LibraryCounts(library)
        #expect(counts == LibraryCounts(models: 4, prints: 2, captures: 2, folders: 1))
    }

    @Test func pastJobsReadAsWords() {
        let job = JobRecord(id: "1", file: "parts/tower.gcode", state: .complete, printingTime: 3 * 3600 + 12 * 60)
        let text = PrinterHistoryText.detail(job)
        #expect(text.hasPrefix("Finished"))
        #expect(text.contains("3"))
    }
}
