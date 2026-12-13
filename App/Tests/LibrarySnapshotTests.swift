// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ProjectFormat
import ProjectStore
@testable import Forge

/// Library, its menus, the empty Library and a project page at every layout class and with
/// accessibility text (forge D-25), on demo mode's sample projects written with a fixed date.
/// Thumbnails draw as placeholders so references don't depend on Quick Look's timing.
/// References live in `Snapshots/library-*.png`; rendering and comparing as in `WorkspaceSnapshotTests`.
@Suite("Library snapshots", .serialized) @MainActor struct LibrarySnapshotTests {
    nonisolated static let cases = WorkspaceSnapshotTests.cases.filter { !$0.sliced }
    static let written = Date(timeIntervalSinceReferenceDate: 787_000_000)

    /// Library showing the samples, with the view settings at their defaults.
    static func samples() async throws -> ProjectsStore {
        for key in ["library.sort", "library.layout", "library.groupByProject"] { UserDefaults.standard.removeObject(forKey: key) }
        try DemoContent.write(now: written, fresh: true)
        let store = ProjectsStore.shared
        store.showSamples(true)
        await store.refresh(force: true)
        for _ in 0..<100 where store.isRefreshing || store.state == .loading { try await Task.sleep(for: .milliseconds(100)) }
        guard case .loaded(let library) = store.state else { throw CancellationError() }
        await LibraryDetails.shared.load(library.allProjects, location: store.location(of:))
        return store
    }

    /// Puts Library back on the person's folders afterwards, so later suites (the tab bar's)
    /// don't depend on running after this one.
    private func render(_ view: some View, _ c: WorkspaceSnapshotTests.Case, named name: String) async throws {
        defer { ProjectsStore.shared.showSamples(false) }
        let view = view
            .environment(\.drawsLibraryThumbnails, false)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "\(name)-\(c.name)")
    }

    @Test(arguments: cases)
    func library(_ c: WorkspaceSnapshotTests.Case) async throws {
        _ = try await Self.samples()
        try await render(NavigationStack { ProjectsView() }, c, named: "library")
    }

    @Test func libraryAsList() async throws {
        _ = try await Self.samples()
        UserDefaults.standard.set(LibraryLayout.list.rawValue, forKey: "library.layout")
        defer { UserDefaults.standard.removeObject(forKey: "library.layout") }
        try await render(NavigationStack { ProjectsView() }, Self.cases[0], named: "library-list")
    }

    @Test(arguments: cases)
    func projectPage(_ c: WorkspaceSnapshotTests.Case) async throws {
        let store = try await Self.samples()
        guard case .loaded(let library) = store.state,
              let vase = library.allProjects.first(where: { $0.name == "Twisted Vase" }) else { throw CancellationError() }
        try await render(NavigationStack { ProjectDetailView(project: vase, store: store) }, c, named: "library-project")
    }

    @Test(arguments: cases)
    func empty(_ c: WorkspaceSnapshotTests.Case) async throws {
        let folder = LibraryFolder(id: LibraryFolder.appFolderID, url: URL.documentsDirectory, name: "Thingforge", isAppFolder: true, isSaveLocation: true)
        let view = NavigationStack {
            EmptyLibraryView(saveFolder: folder, findModel: {}, importFile: {}, addFolder: {})
                .navigationTitle("Library")
                .navigationBarTitleDisplayMode(.inline)
        }
        try await render(view, c, named: "library-empty")
    }

    /// The menus' items, drawn as a list (an open system menu can't be drawn offscreen).
    @Test func menus() async throws {
        let store = try await Self.samples()
        let view = NavigationStack {
            List {
                Section("Title menu") { LibraryTitleMenu(store: store) {} }
                LibrarySortMenuItems(sort: .constant(.lastTouched), layout: .constant(.grid), groupsByProject: .constant(true))
                Section("＋") { LibraryAddMenuItems(newPlate: {}, importFile: {}, addFolder: {}) }
            }
            .navigationTitle("Library menus")
        }
        try await render(view, Self.cases[0], named: "library-menus")
    }
}
