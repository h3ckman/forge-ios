// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ProjectFormat
import ProjectStore
@testable import Forge

/// Library, a folder (browsed, everything inside, columns), its menus, Get Info, the empty
/// Library and a project page (forge D-25; `docs/ui/snapshot-tests.md`), on demo mode's sample
/// projects written with a fixed date and on a folder tree made up in memory.
/// Thumbnails draw as placeholders so references don't depend on Quick Look's timing.
/// References live in `Snapshots/library-*.png`; drawn and compared with `Snapshot`.
@Suite("Library snapshots", .serialized) @MainActor struct LibrarySnapshotTests {
    nonisolated static let written = Date(timeIntervalSinceReferenceDate: 787_000_000)
    static let settings = ["library.sort", "library.layout", "library.groupByProject", "library.foldersFirst", "library.showEverything"]

    /// A folder like Alex's: category folders of projects, a loose model and a print.
    nonisolated static let tree: ProjectGroup = {
        let root = URL(fileURLWithPath: "/Library Snapshot/3d Printing", isDirectory: true)
        func file(_ path: String, _ kind: ProjectFile.Kind, folder: String = "", size: Int64 = 480_000) -> ProjectFile {
            ProjectFile(url: root.appendingPathComponent(path), kind: kind, folder: folder, size: size, modified: written)
        }
        func project(_ path: String, _ files: [ProjectFile]) -> Project {
            Project(url: root.appendingPathComponent(path), name: (path as NSString).lastPathComponent, files: files, isForgeProject: false)
        }
        let minis = ProjectGroup(url: root.appendingPathComponent("Minis"), name: "Minis", groups: [], projects: [
            project("Minis/Dragon", [file("Minis/Dragon/dragon.stl", .model), file("Minis/Dragon/v1/dragon.gcode", .gcode, folder: "v1")]),
            project("Minis/Knight", [file("Minis/Knight/knight.stl", .model)]),
        ], files: [])
        let household = ProjectGroup(url: root.appendingPathComponent("Household"), name: "Household", groups: [], projects: [
            project("Household/Shelf Bracket", [file("Household/Shelf Bracket/bracket.3mf", .model)]),
        ], files: [file("Household/hook.stl", .model, folder: "")])
        return ProjectGroup(url: root, name: "3d Printing", groups: [household, minis], projects: [
            project("Phone Stand", [file("Phone Stand/stand.stl", .model), file("Phone Stand/stand.gcode", .gcode)]),
        ], files: [file("benchy.gcode", .gcode, size: 2_400_000), file("mug.usdz", .model, size: 9_000_000)])
    }()

    private func clearSettings() {
        for key in Self.settings { UserDefaults.standard.removeObject(forKey: key) }
    }

    private func folder(_ layout: LibraryLayout = .grid, everything: Bool = false) -> some View {
        UserDefaults.standard.set(layout.rawValue, forKey: "library.layout")
        UserDefaults.standard.set(everything ? LibraryFolder.path(of: Self.tree.url) : "", forKey: "library.showEverything")
        return NavigationStack {
            LibraryBrowser(library: Self.tree, key: LibraryFolder.path(of: Self.tree.url), store: .shared, path: .constant([]))
                .navigationTitle("3d Printing")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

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

    /// Puts Library back on the person's folders afterwards, so later suites (the tab bar's)
    /// don't depend on running after this one.
    private func render(_ view: some View, _ layout: Snapshot.Layout, named name: String) async throws {
        defer { ProjectsStore.shared.showSamples(false) }
        let image = try await AppSnapshot.render(view.environment(\.drawsLibraryThumbnails, false).appStores(), in: layout)
        try Snapshot.assert(image, named: "\(name)-\(layout.name)")
    }

    @Test(arguments: Snapshot.Layout.screen)
    func library(_ c: Snapshot.Layout) async throws {
        _ = try await Self.samples()
        try await render(LibraryStack(), c, named: "library")
    }

    @Test(arguments: Snapshot.Layout.screen)
    func folderBrowsed(_ c: Snapshot.Layout) async throws {
        defer { clearSettings() }
        try await render(folder(), c, named: "library-folder")
    }

    @Test func folderAsList() async throws {
        defer { clearSettings() }
        try await render(folder(.list), .compact, named: "library-folder-list")
    }

    @Test func folderEverythingInside() async throws {
        defer { clearSettings() }
        try await render(folder(everything: true), .compact, named: "library-folder-everything")
    }

    /// Columns exist only at regular width.
    @Test func folderInColumns() async throws {
        defer { clearSettings() }
        try await render(folder(.columns), .expanded, named: "library-folder-columns")
    }

    @Test(arguments: [Snapshot.Layout.compact, .compactAX])
    func getInfo(_ c: Snapshot.Layout) async throws {
        let print = LibraryItem.file(Self.tree.files[0], in: nil)
        let view = NavigationStack { LibraryInfoView(item: print, store: .shared, opener: LibraryOpener()) {} }
        try await render(view, c, named: "library-info")
    }

    @Test func libraryAsList() async throws {
        _ = try await Self.samples()
        UserDefaults.standard.set(LibraryLayout.list.rawValue, forKey: "library.layout")
        defer { UserDefaults.standard.removeObject(forKey: "library.layout") }
        try await render(LibraryStack(), .compact, named: "library-list")
    }

    @Test(arguments: Snapshot.Layout.screen)
    func projectPage(_ c: Snapshot.Layout) async throws {
        let store = try await Self.samples()
        guard case .loaded(let library) = store.state,
              let vase = library.allProjects.first(where: { $0.name == "Twisted Vase" }) else { throw CancellationError() }
        try await render(NavigationStack { ProjectDetailView(project: vase, store: store) }, c, named: "library-project")
    }

    @Test(arguments: Snapshot.Layout.screen)
    func empty(_ c: Snapshot.Layout) async throws {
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
                LibraryViewMenuItems(layout: .constant(.grid), sort: .constant(.name), foldersFirst: .constant(true),
                                     groupsByProject: .constant(true), showsEverything: .constant(false), isFlat: false, offersColumns: true)
                Section("＋") { LibraryAddMenuItems(newPlate: {}, importFile: {}, addFolder: {}) }
            }
            .navigationTitle("Library menus")
        }
        try await render(view, .compact, named: "library-menus")
    }
}
