// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
@testable import Forge

/// What Library shows: browsing a folder, *Show Everything Inside*, scopes, search, sort,
/// *Group by Project* and the folder filter.
@Suite("Library contents") struct LibraryTests {
    static let root = URL(fileURLWithPath: "/Library Test", isDirectory: true)

    static func file(_ path: String, _ kind: ProjectFile.Kind, folder: String = "", days: Double) -> ProjectFile {
        ProjectFile(url: root.appendingPathComponent(path), kind: kind, folder: folder, size: 1000,
                    modified: Date(timeIntervalSinceReferenceDate: days * 86_400))
    }

    static let vase = Project(url: root.appendingPathComponent("Vase"), name: "Vase", files: [
        file("Vase/Vase.stl", .model, days: 10),
        file("Vase/slices/a/Vase.gcode", .gcode, folder: "slices/a", days: 12),
    ], isForgeProject: true)
    static let clip = Project(url: root.appendingPathComponent("Shelves/Clip"), name: "Clip", files: [
        file("Shelves/Clip/Clip.3mf", .model, days: 20),
    ], isForgeProject: false)
    static let scan = Project(url: root.appendingPathComponent("Mug Scan"), name: "Mug Scan", files: [
        file("Mug Scan/captures/one/model.stl", .model, folder: "captures/one", days: 5),
    ], isForgeProject: true)
    static let loose = file("Bracket.gcode", .gcode, days: 1)

    static let library = ProjectGroup(
        url: root, name: "Library Test",
        groups: [ProjectGroup(url: root.appendingPathComponent("Shelves"), name: "Shelves", groups: [], projects: [clip], files: [])],
        projects: [scan, vase], files: [loose])

    static let details: [URL: ProjectDetails] = [
        scan.url: ProjectDetails(captures: [.init(id: scan.url.appendingPathComponent("captures/one"), description: "Coffee mug",
                                                  photos: 3, dimensions: 4, created: .distantPast)]),
    ]

    func names(_ contents: LibraryContents) -> [String] { contents.items.map(\.name) }

    @Test func lastTouchedFirst() {
        #expect(names(LibraryContents(library: Self.library)) == ["Clip", "Vase", "Mug Scan", "Bracket"])
    }

    @Test func byName() {
        #expect(names(LibraryContents(library: Self.library, sort: .name)) == ["Bracket", "Clip", "Mug Scan", "Vase"])
    }

    @Test func scopes() {
        var contents = LibraryContents(library: Self.library, details: Self.details)
        contents.scope = .models
        #expect(names(contents) == ["Clip", "Vase"])
        contents.scope = .prints
        #expect(names(contents) == ["Vase", "Bracket"])
        contents.scope = .captures
        #expect(names(contents) == ["Mug Scan"])
    }

    @Test func searchMatchesFilesAndCaptures() {
        #expect(names(LibraryContents(library: Self.library, query: "gcode")) == ["Vase", "Bracket"])
        #expect(names(LibraryContents(library: Self.library, query: "mug", details: Self.details)) == ["Mug Scan"])
    }

    @Test func eachFileWhenNotGrouped() {
        let contents = LibraryContents(library: Self.library, groupsByProject: false)
        #expect(contents.items.count == 5)
        #expect(contents.items.allSatisfy { if case .file = $0 { true } else { false } })
    }

    @Test func onlyOneFolder() {
        let contents = LibraryContents(library: Self.library, folder: Self.root.appendingPathComponent("Shelves"))
        #expect(names(contents) == ["Clip"])
    }

    @Test func summaries() {
        let vase = LibraryItem.project(Self.vase)
        let record = ProjectDetails(prints: [Self.vase.files[1].url: .init(created: nil, duration: .seconds(3 * 3600 + 12 * 60), grams: 12, printer: nil)])
        #expect(vase.summary(record).hasPrefix("1 model · prints in 3"))
        #expect(LibraryItem.project(Self.clip).summary(nil) == "1 model · not sliced yet")
        let scan = LibraryItem.project(Self.scan)
        #expect(scan.isCapture(Self.details[Self.scan.url]))
        #expect(scan.summary(Self.details[Self.scan.url]) == "Capture · 3 photos · 4 sizes")
    }

    @Test func browsingShowsAFoldersOwnItemsFoldersFirst() {
        let contents = LibraryContents(library: Self.library, sort: .name, flattens: false)
        #expect(!contents.isFlat)
        #expect(names(contents) == ["Shelves", "Bracket", "Mug Scan", "Vase"])
        #expect(contents.items.first.map { if case .folder = $0 { true } else { false } } == true)
    }

    @Test func foldersSortWithTheRestWhenNotFirst() {
        let contents = LibraryContents(library: Self.library, sort: .name, flattens: false, foldersFirst: false)
        #expect(names(contents) == ["Bracket", "Mug Scan", "Shelves", "Vase"])
    }

    @Test func aSearchOrAKindLooksInsideFolders() {
        var contents = LibraryContents(library: Self.library, query: "clip", flattens: false)
        #expect(contents.isFlat)
        #expect(names(contents) == ["Clip"])
        contents.query = ""
        contents.scope = .models
        #expect(names(contents) == ["Clip", "Vase"])
    }

    @Test func sortByKindAndSize() {
        #expect(names(LibraryContents(library: Self.library, sort: .kind, flattens: false)) == ["Shelves", "Mug Scan", "Vase", "Bracket"])
        #expect(names(LibraryContents(library: Self.library, sort: .size)) == ["Vase", "Bracket", "Clip", "Mug Scan"])
    }

    @Test func folderSummaryCountsItsItems() {
        let shelves = Self.library.groups[0]
        #expect(LibraryItem.folder(shelves).summary(nil) == "1 item")
        #expect(LibraryItem.folder(Self.library).modified == Date(timeIntervalSinceReferenceDate: 20 * 86_400))
    }

    @Test func whatOpensIn3D() {
        let stl = Self.file("a.stl", .model, days: 0)
        let step = Self.file("a.step", .model, days: 0)
        let usdz = Self.file("a.usdz", .model, days: 0)
        #expect(stl.opensOnPlate && stl.opensIn3D)
        #expect(!step.opensIn3D)
        #expect(usdz.isUSDZ && usdz.opensIn3D && !usdz.opensOnPlate)
        #expect(Self.loose.opensIn3D)
    }
}
