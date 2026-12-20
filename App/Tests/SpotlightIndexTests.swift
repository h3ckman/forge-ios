// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import ProjectFormat
import ProjectStore
import Testing
@testable import Forge

/// Spotlight and Open Project: nothing from demo mode is indexed (`ProjectIndex.contents`), and
/// opening a project takes the rebuilt screens' link with the switch on, Library's old page with
/// it off (`ProjectRoute`).
@Suite("Spotlight and Open Project") @MainActor struct SpotlightIndexTests {
    private let own = PrinterRecord(name: "Ender", connection: .init(connector: .moonraker, address: "ender.local"))
    private let bracket = Project(url: URL(filePath: "/tmp/Library/Bracket", directoryHint: .isDirectory), name: "Bracket",
                                  files: [], isForgeProject: true)

    @Test func outsideDemoModeEverythingIsIndexed() {
        let contents = ProjectIndex.contents(demo: false, printers: [own], projects: [bracket])
        #expect(contents.printers.map(\.id) == [own.id])
        #expect(contents.projects == [bracket])
        #expect(!contents.removesProjects)
        #expect(contents.removedPrinters.isEmpty)
    }

    @Test func demoModeIndexesNoSamplesAndNotTheSimulatedPrinter() {
        let samples = Project(url: DemoContent.folder.appending(path: "Twisted Vase"), name: "Twisted Vase", files: [], isForgeProject: true)
        let contents = ProjectIndex.contents(demo: true, printers: [own, DemoMode.printerRecord], projects: [samples])
        #expect(contents.printers.map(\.id) == [own.id], "the person's own printers stay; the simulated one never goes in")
        #expect(contents.projects.isEmpty)
    }

    @Test func turningDemoModeOnTakesOutWhatWasIndexed() {
        let contents = ProjectIndex.contents(demo: true, printers: [own], projects: [])
        #expect(contents.removesProjects, "the person's projects come out while Library shows only the samples")
        #expect(contents.removedPrinters == [DemoMode.printerID])
    }

    @Test func switchOffOpensLibrarysOldPage() {
        let projects = ProjectsStore(samples: true)
        #expect(ProjectRoute.to(bracket.url, rebuilt: false, projects: projects) == .show(bracket.url))
    }

    @Test func switchOnOpensTheProjectLink() throws {
        let projects = ProjectsStore(samples: true)
        let folder = try #require(projects.folders.first)
        let url = folder.url.appending(path: "Hooks/Rail Hook", directoryHint: .isDirectory)
        #expect(ProjectRoute.to(url, rebuilt: true, projects: projects) == .link(.libraryProject(location: folder.id, path: "Hooks/Rail Hook")))
    }

    @Test func switchOnRefusesAFolderOutsideLibrary() {
        let projects = ProjectsStore(samples: true)
        #expect(ProjectRoute.to(bracket.url, rebuilt: true, projects: projects) == .notInLibrary)
        let router = AppRouter()
        #expect(throws: ProjectRouteError.notInLibrary("Bracket")) {
            try ProjectRoute.notInLibrary.open(name: "Bracket", router: router, library: PrinterLibrary(records: []), projects: projects)
        }
        #expect(router.project == nil)
    }

    @Test func eitherRouteShowsTheProjectInLibrary() throws {
        let projects = ProjectsStore(samples: true)
        let folder = try #require(projects.folders.first)
        let url = folder.url.appending(path: "Twisted Vase", directoryHint: .isDirectory)
        for rebuilt in [false, true] {
            let router = AppRouter()
            try ProjectRoute.to(url, rebuilt: rebuilt, projects: projects)
                .open(name: "Twisted Vase", router: router, library: PrinterLibrary(records: []), projects: projects)
            #expect(router.tab == .projects)
            #expect(router.project.map(LibraryFolder.path(of:)) == LibraryFolder.path(of: url))
        }
    }

    @Test func entitiesShowTheirThumbnail() {
        let png = Data([0x89, 0x50, 0x4E, 0x47])
        #expect(ProjectEntity(bracket, thumbnail: png).attributeSet.thumbnailData == png)
        #expect(ProjectEntity(bracket).attributeSet.thumbnailData == nil)
    }
}
