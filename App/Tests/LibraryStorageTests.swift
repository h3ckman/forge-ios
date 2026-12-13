// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SwiftUI
import Testing
import UIKit
import UniformTypeIdentifiers
import ForgeUI
import ProjectStore
@testable import Forge

/// The Library's storage (forge D-12 rev 6): several folders read together, one save
/// location, a folder that goes away, and the first-save note shown once.
@Suite("Library storage", .serialized) @MainActor
struct LibraryStorageTests {
    final class Fixture {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ls-\(UUID().uuidString)", isDirectory: true)
        let defaults = UserDefaults(suiteName: "ls-\(UUID().uuidString)")!
        var app: URL { root.appendingPathComponent("App", isDirectory: true) }

        init() throws {
            try project("App/Benchy")
        }

        @discardableResult
        func project(_ path: String) throws -> URL {
            let url = root.appendingPathComponent(path, isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try Data("; test\n".utf8).write(to: url.appendingPathComponent("\(url.lastPathComponent).gcode"))
            return url
        }

        var list: LibraryFolderList {
            LibraryFolderList(defaults: defaults, appFolder: app, appFolderName: "Thingforge", bookmarks: LibraryFolderList.Bookmarks(
                make: { Data($0.path.utf8) },
                resolve: { (URL(fileURLWithPath: String(decoding: $0, as: UTF8.self), isDirectory: true), false) }
            ))
        }

        @MainActor func store() -> ProjectsStore { ProjectsStore(list: list, defaults: defaults, samples: false) }

        deinit { try? FileManager.default.removeItem(at: root) }
    }

    private func names(_ store: ProjectsStore) -> [String] {
        guard case .loaded(let library) = store.state else { return [] }
        return library.allProjects.map(\.name).sorted()
    }

    @Test("Library reads every folder and each project knows its folder")
    func severalFolders() async throws {
        let f = try Fixture()
        let shelf = try f.project("Shelf/Bracket").deletingLastPathComponent()
        let store = f.store()
        await store.addFolder(shelf, saveHere: false)
        #expect(store.folders.map(\.name) == ["Thingforge", "Shelf"])
        #expect(names(store) == ["Benchy", "Bracket"])
        #expect(store.libraries.count == 2)
        guard case .loaded(let library) = store.state else { Issue.record("not loaded"); return }
        let bracket = try #require(library.allProjects.first { $0.name == "Bracket" })
        let benchy = try #require(library.allProjects.first { $0.name == "Benchy" })
        #expect(store.folder(of: bracket)?.name == "Shelf")
        #expect(store.folder(of: benchy)?.isAppFolder == true)
        #expect(store.location(of: bracket.url) == .chosenFolder(store.folders[1].url))
    }

    @Test("Saving goes to the app's own folder until another folder is chosen")
    func saveLocation() async throws {
        let f = try Fixture()
        let shelf = try f.project("Shelf/Bracket").deletingLastPathComponent()
        let store = f.store()
        #expect(store.saveLocation == .onThisDevice(f.app))
        #expect(store.saveFolder.isAppFolder)
        await store.addFolder(shelf, saveHere: true)
        #expect(store.saveFolder.name == "Shelf")
        #expect(store.usesChosenFolder)
        let shelfID = store.saveFolder.id
        store.setSaveLocation(LibraryFolder.appFolderID)
        #expect(store.saveLocation == .onThisDevice(f.app))
        store.removeFolder(shelfID)
        #expect(store.folders.count == 1)
    }

    @Test("The old single bookmark becomes a folder that is the save location")
    func migration() async throws {
        let f = try Fixture()
        let old = try f.project("3D Printing/Hook").deletingLastPathComponent()
        f.defaults.set(Data(old.path.utf8), forKey: LibraryFolderList.legacyBookmarkKey)
        let store = f.store()
        #expect(store.folders.count == 2)
        #expect(store.saveFolder.name == "3D Printing")
        await store.refresh(force: true)
        #expect(names(store) == ["Benchy", "Hook"])
    }

    @Test("A folder that disappears is skipped and named in the note; the rest still show")
    func folderDisappears() async throws {
        let f = try Fixture()
        let shelf = try f.project("Shelf/Bracket").deletingLastPathComponent()
        let store = f.store()
        await store.addFolder(shelf, saveHere: true)
        try FileManager.default.removeItem(at: shelf)
        await store.refresh(force: true)
        #expect(store.folders[1].isReachable == false)
        #expect(store.saveFolder.isAppFolder)
        #expect(names(store) == ["Benchy"])
        #expect(store.notice?.contains("Shelf") == true)
    }

    @Test("The first-save note shows after the first save on this device, and only once")
    func firstSaveNote() async throws {
        let f = try Fixture()
        let store = f.store()
        #expect(!store.firstSaveNoteDue)
        func announceSave(into root: URL) async {
            NotificationCenter.default.post(name: ProjectWriter.didCreateProject, object: root.appendingPathComponent("New"),
                                            userInfo: [ProjectWriter.locationKey: root])
            for _ in 0..<50 where !store.firstSaveNoteDue { try? await Task.sleep(for: .milliseconds(10)) }
        }
        await announceSave(into: f.app)
        #expect(store.firstSaveNoteDue)
        store.dismissFirstSaveNote()
        #expect(!store.firstSaveNoteDue)
        await announceSave(into: f.app)
        #expect(!store.firstSaveNoteDue)
        #expect(!f.store().firstSaveNoteDue, "a new launch remembers")
    }

    @Test("No note when the first save already went to a chosen folder")
    func noNoteForChosenFolder() async throws {
        let f = try Fixture()
        let shelf = try f.project("Shelf/Bracket").deletingLastPathComponent()
        let store = f.store()
        await store.addFolder(shelf, saveHere: true)
        NotificationCenter.default.post(name: ProjectWriter.didCreateProject, object: nil, userInfo: [ProjectWriter.locationKey: shelf])
        try await Task.sleep(for: .milliseconds(100))
        #expect(!store.firstSaveNoteDue)
        #expect(f.defaults.bool(forKey: ProjectsStore.firstSaveNoteShownKey))
    }

    // MARK: Adding a folder (forge-ios#176)

    @Test("The folder picker adds a folder even though SwiftUI clears isPresented before its completion")
    func pickerKeepsItsKind() {
        let shelf = URL(fileURLWithPath: "/tmp/Shelf", isDirectory: true)
        var picker = LibraryPicker()
        picker.show(.folder)
        #expect(picker.isPresented)
        #expect(picker.allowedContentTypes == [.folder])
        picker.isPresented = false  // what SwiftUI does before it calls the completion
        #expect(picker.outcome(of: .success([shelf])) == .addFolder(shelf))
        #expect(picker.outcome(of: .failure(CocoaError(.userCancelled))) == .nothing)

        picker.show(.file)
        picker.isPresented = false
        #expect(picker.outcome(of: .success([shelf])) == .importFiles([shelf]))
    }

    @Test("Adding a big folder settles: one new list, and the main actor stays free")
    func addingSettles() async throws {
        let f = try Fixture()
        for i in 0..<400 { try f.project("Shelf/Part \(i)") }
        let shelf = f.root.appendingPathComponent("Shelf", isDirectory: true)
        let store = f.store()
        await store.refresh(force: true)
        #expect(names(store) == ["Benchy"])

        let changes = Changes(store)
        let stall = await longestStall(until: { changes.done }) {
            Task {
                await store.addFolder(shelf, saveHere: false)
                changes.done = true
            }
        }
        try await Task.sleep(for: .milliseconds(100))
        #expect(stall < .milliseconds(250), "the main actor stalled for \(stall)")
        #expect(names(store).count == 401)
        #expect(changes.state == 1, "the list was replaced \(changes.state) times")
        #expect(changes.folders == 1, "the folders changed \(changes.folders) times")

        // Settled: nothing else changes once the read is done.
        let settled = (changes.state, changes.folders)
        try await Task.sleep(for: .milliseconds(300))
        #expect(changes.state == settled.0 && changes.folders == settled.1)
    }

    @Test("Comparing folders never asks the file system: /private/var and /var are one folder")
    func folderPaths() {
        #expect(LibraryFolder.path(of: URL(fileURLWithPath: "/private/var/mobile/Shelf/")) == "/var/mobile/Shelf")
        #expect(LibraryFolder.path(of: URL(fileURLWithPath: "/var/mobile/Shelf/../Shelf/Part")) == "/var/mobile/Shelf/Part")
    }

    /// Counts how often the store's list and folders change.
    @MainActor final class Changes {
        let store: ProjectsStore
        var state = 0, folders = 0
        var done = false

        init(_ store: ProjectsStore) {
            self.store = store
            watchState()
            watchFolders()
        }

        private func watchState() {
            withObservationTracking { _ = store.state } onChange: { Task { @MainActor in self.state += 1; self.watchState() } }
        }

        private func watchFolders() {
            withObservationTracking { _ = store.folders } onChange: { Task { @MainActor in self.folders += 1; self.watchFolders() } }
        }
    }

    /// Runs `work` and measures the longest the main actor went without a turn meanwhile.
    private func longestStall(until done: () -> Bool, _ work: () -> Void) async -> Duration {
        let clock = ContinuousClock()
        var last = clock.now, worst = Duration.zero
        work()
        let started = clock.now
        while !done(), clock.now - started < .seconds(30) {
            try? await Task.sleep(for: .milliseconds(2))
            let now = clock.now
            worst = max(worst, now - last)
            last = now
        }
        return worst
    }

    // MARK: Snapshots

    @Test("The first-save note and Save to, at every layout class", arguments: PrinterSetupSnapshotTests.cases)
    func snapshots(_ c: PrinterSetupSnapshotTests.Case) async throws {
        let f = try Fixture()
        let shelf = try f.project("Shelf/Bracket").deletingLastPathComponent()
        let store = f.store()
        await store.addFolder(shelf, saveHere: false)
        let view = NavigationStack {
            Form {
                Section { SaveToRow(store: store) }
                Section { FirstSaveNote(store: store) }
            }
            .navigationTitle("Save")
        }
        .environment(\.workspaceLayout, c.layout)
        .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "library-save-\(c.name)")
    }
}
