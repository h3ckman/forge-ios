// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectStore

/// Several folders and one save location (forge D-12 rev 6), with bookmarks that are just the
/// path, so the tests run where security-scoped bookmarks don't.
@Suite("Library folders")
struct LibraryFolderListTests {
    final class Fixture {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lf-\(UUID().uuidString)", isDirectory: true)
        let defaults = UserDefaults(suiteName: "lf-\(UUID().uuidString)")!
        var app: URL { root.appendingPathComponent("App", isDirectory: true) }

        func folder(_ name: String) throws -> URL {
            let url = root.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        }

        static let pathBookmarks = LibraryFolderList.Bookmarks(
            make: { Data($0.path.utf8) },
            resolve: { data in
                let path = String(decoding: data, as: UTF8.self)
                guard !path.hasSuffix("revoked") else { throw CocoaError(.fileNoSuchFile) }
                return (URL(fileURLWithPath: path, isDirectory: true), false)
            }
        )

        var list: LibraryFolderList {
            LibraryFolderList(defaults: defaults, appFolder: app, appFolderName: "Thingforge", bookmarks: Self.pathBookmarks)
        }

        deinit { try? FileManager.default.removeItem(at: root) }
    }

    @Test("A fresh install has only the app's own folder, and saves there")
    func fresh() {
        let f = Fixture()
        let folders = f.list.folders()
        #expect(folders.count == 1)
        #expect(folders[0].id == LibraryFolder.appFolderID)
        #expect(folders[0].isAppFolder && folders[0].isSaveLocation && folders[0].isReachable)
        #expect(f.list.saveLocation == .onThisDevice(f.app))
    }

    @Test("Added folders are listed in order; exactly one is the save location")
    func several() throws {
        let f = Fixture()
        let prints = try f.folder("Prints")
        let shared = try f.folder("Shared")
        let printsID = try f.list.add(prints, saveHere: false)
        let sharedID = try f.list.add(shared, saveHere: true)
        var folders = f.list.folders()
        #expect(folders.map(\.name) == ["Thingforge", "Prints", "Shared"])
        #expect(folders.filter(\.isSaveLocation).map(\.id) == [sharedID])
        #expect(f.list.saveLocation == .chosenFolder(shared))

        try f.list.setSaveLocation(printsID)
        folders = f.list.folders()
        #expect(folders.filter(\.isSaveLocation).map(\.id) == [printsID])

        try f.list.setSaveLocation(LibraryFolder.appFolderID)
        #expect(f.list.saveLocation == .onThisDevice(f.app))
        #expect(throws: LibraryFolderList.ListError.notAdded) { try f.list.setSaveLocation(UUID()) }
    }

    @Test("Adding a folder twice keeps one entry; the app's own folder is never added")
    func duplicates() throws {
        let f = Fixture()
        let prints = try f.folder("Prints")
        let first = try f.list.add(prints, saveHere: false)
        let again = try f.list.add(prints.appendingPathComponent("."), saveHere: true)
        #expect(first == again)
        #expect(f.list.folders().count == 2)
        #expect(f.list.folders()[1].isSaveLocation)
        try FileManager.default.createDirectory(at: f.app, withIntermediateDirectories: true)
        #expect(try f.list.add(f.app, saveHere: true) == LibraryFolder.appFolderID)
        #expect(f.list.folders().count == 2)
        #expect(f.list.folders()[0].isSaveLocation)
    }

    @Test("Removing the save location hands saving back to the app's own folder")
    func remove() throws {
        let f = Fixture()
        let id = try f.list.add(try f.folder("Prints"), saveHere: true)
        try f.list.remove(id)
        #expect(f.list.folders().count == 1)
        #expect(f.list.folders()[0].isSaveLocation)
        #expect(throws: LibraryFolderList.ListError.appFolder) { try f.list.remove(LibraryFolder.appFolderID) }
    }

    @Test("The single bookmark from before becomes an added folder that is the save location")
    func migration() throws {
        let f = Fixture()
        let old = try f.folder("3D Printing")
        f.defaults.set(Data(old.path.utf8), forKey: LibraryFolderList.legacyBookmarkKey)
        let folders = f.list.folders()
        #expect(folders.count == 2)
        #expect(folders[1].name == "3D Printing")
        #expect(folders[1].isSaveLocation && folders[1].isReachable && !folders[1].isAppFolder)
        #expect(f.list.saveLocation == .chosenFolder(old))
        #expect(f.defaults.data(forKey: LibraryFolderList.legacyBookmarkKey) == nil)
        #expect(f.list.folders().count == 2, "migrates once")
    }

    @Test("A folder that disappears stays listed as unreachable, and saving falls back")
    func disappears() throws {
        let f = Fixture()
        let prints = try f.folder("Prints")
        let id = try f.list.add(prints, saveHere: true)
        try FileManager.default.removeItem(at: prints)
        let folders = f.list.folders()
        let lost = try #require(folders.first { $0.id == id })
        #expect(!lost.isReachable)
        #expect(!lost.isSaveLocation)
        #expect(lost.name == "Prints")
        #expect(f.list.saveLocation == .onThisDevice(f.app))

        try FileManager.default.createDirectory(at: prints, withIntermediateDirectories: true)
        #expect(f.list.folders().first { $0.id == id }?.isSaveLocation == true, "the choice comes back with the folder")
    }

    @Test("A folder whose access ended (bookmark no longer resolves) is unreachable")
    func revoked() throws {
        let f = Fixture()
        let id = try f.list.add(try f.folder("revoked"), saveHere: true)
        let lost = try #require(f.list.folders().first { $0.id == id })
        #expect(!lost.isReachable)
        #expect(f.list.folders()[0].isSaveLocation)
    }

    @Test("Saving a new project announces it with the folder it went into", .enabled(if: SystemServices.available))
    func announces() async throws {
        let f = Fixture()
        let staged = try f.folder("staged")
        try Data("{}".utf8).write(to: staged.appendingPathComponent("forge.json"))
        let target = try f.folder("Library")
        let announced = Announcements()
        let observer = NotificationCenter.default.addObserver(forName: ProjectWriter.didCreateProject, object: nil, queue: nil) { note in
            announced.add(note.userInfo?[ProjectWriter.locationKey] as? URL)
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        let project = try await ProjectWriter.createProject(named: "Hook", from: staged, in: .onThisDevice(target))
        #expect(project.lastPathComponent == "Hook")
        #expect(announced.urls.contains(target))
    }

    final class Announcements: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: [URL] = []
        func add(_ url: URL?) { lock.withLock { if let url { stored.append(url) } } }
        var urls: [URL] { lock.withLock { stored } }
    }
}
