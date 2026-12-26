// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import PrinterKit
import ProjectFormat
import SwiftUI
import Testing
import TipKit
@testable import Forge

@Suite("Search") @MainActor
struct SearchTests {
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

    /// Another tab's *Search everywhere for "…"* switches to Search, and Search takes the
    /// query once.
    @Test func searchQueryFillsTheFieldOnce() {
        let router = AppRouter()
        router.search("hook")
        #expect(router.tab == .search)
        #expect(router.takeSearchQuery() == "hook")
        #expect(router.searchQuery == nil)
        #expect(router.takeSearchQuery() == nil)
    }

    @Test func theSignInCardWaitsForASiteToOffer() {
        #expect(!SearchBrowseState().needsSignIn)
        #expect(Self.state(signedIn: false).needsSignIn)
        #expect(!Self.state(signedIn: true).needsSignIn)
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

    /// A draft saved with sizes and no photos has no files to list, only its `capture.json`.
    @Test func aScanWithoutFilesIsCounted() {
        let url = URL(fileURLWithPath: "/lib/Hook")
        let project = Project(url: url, name: "Hook", files: [], isForgeProject: true)
        let library = ProjectGroup(url: URL(fileURLWithPath: "/lib"), name: "lib", groups: [], projects: [project], files: [])
        let scan = ProjectDetails.Capture(id: url.appendingPathComponent("captures/2026-12-22T1724"), description: "Hook",
                                          photos: 0, dimensions: 11, created: .distantPast)
        let counts = LibraryCounts(library, details: [url: ProjectDetails(captures: [scan])])
        #expect(counts.captures == 1)
    }
}
