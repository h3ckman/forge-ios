// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import PrinterKit
import ProjectStore
import Testing
@testable import Forge

@Test func sectionsAreDistinct() {
    let all: Set<RootView.Section> = [.discover, .create, .projects, .printer, .search]
    #expect(all.count == 5)
}

@MainActor @Suite struct AppRouterTests {
    @Test func searchQuerySwitchesToSearch() {
        let router = AppRouter()
        router.search("benchy")
        #expect(router.tab == .search)
        #expect(router.searchQuery == "benchy")
        router.searchQuery = nil
        #expect(router.tab == .search)
    }

    @Test func libraryFilterSwitchesToLibrary() {
        let router = AppRouter()
        let folder = LibraryFolderID()
        router.showLibrary(.folder(folder))
        #expect(router.tab == .projects)
        #expect(router.libraryFilter == .folder(folder))
    }
}

@MainActor @Test func aSidebarRowKeepsItsSelection() {
    let router = AppRouter()
    router.tab = .library(.prints)
    router.libraryFilter = .prints
    #expect(router.tab == .library(.prints))
}

/// The selected tab as the window keeps it (SWIFTUI-8).
@Suite struct StoredTabTests {
    static let folder = UUID(), printer = UUID()

    @Test(arguments: [RootView.Section.discover, .create, .projects, .printer, .search, .createPlates,
                      .library(.all), .library(.models), .library(.prints), .library(.captures),
                      .library(.folder(Self.folder)), .savedPrinter(Self.printer)])
    func everyTabRoundTrips(_ tab: RootView.Section) {
        #expect(RootView.Section(storageKey: tab.storageKey) == tab)
    }

    @Test func emptyOrUnknownKeysAreNothing() {
        #expect(RootView.Section(storageKey: "") == nil)
        #expect(RootView.Section(storageKey: "elsewhere") == nil)
        #expect(RootView.Section(storageKey: "printer.not-a-uuid") == nil)
        #expect(RootView.Section(storageKey: "library.folder.") == nil)
    }

    @Test func sidebarRowsFallBackToTheirTabWithoutASidebar() {
        let printers = [Self.printer], folders = [Self.folder]
        #expect(RootView.Section.createPlates.restored(hasSidebar: false, printers: printers, folders: folders) == .create)
        #expect(RootView.Section.library(.prints).restored(hasSidebar: false, printers: printers, folders: folders) == .projects)
        #expect(RootView.Section.library(.folder(Self.folder)).restored(hasSidebar: false, printers: printers, folders: folders) == .projects)
        #expect(RootView.Section.savedPrinter(Self.printer).restored(hasSidebar: false, printers: printers, folders: folders) == .printer)
        #expect(RootView.Section.search.restored(hasSidebar: false, printers: printers, folders: folders) == .search)
    }

    @Test func sidebarRowsStayWhereTheyStillExist() {
        let printers = [Self.printer], folders = [Self.folder]
        #expect(RootView.Section.library(.prints).restored(hasSidebar: true, printers: printers, folders: folders) == .library(.prints))
        #expect(RootView.Section.library(.folder(Self.folder)).restored(hasSidebar: true, printers: printers, folders: folders)
                == .library(.folder(Self.folder)))
        #expect(RootView.Section.library(.folder(UUID())).restored(hasSidebar: true, printers: printers, folders: folders) == .projects)
        #expect(RootView.Section.savedPrinter(UUID()).restored(hasSidebar: true, printers: printers, folders: folders) == .printer)
        #expect(RootView.Section.library(.all).restored(hasSidebar: true, printers: printers, folders: folders) == .projects)
    }
}

/// What `AppRouter.open(_:)` does with each `forge://` link.
@MainActor @Suite struct AppRouterLinkTests {
    private let printer = PrinterRecord(name: "Ender", connection: .init(connector: .moonraker, address: "ender.local"))
    private let projects = ProjectsStore()

    private func open(_ string: String) -> (AppRouter, Bool, PrinterLibrary) {
        let router = AppRouter()
        let library = PrinterLibrary(records: [printer, DemoMode.printerRecord], selectedID: DemoMode.printerID)
        let handled = router.open(URL(string: string)!, library: library, projects: projects)
        return (router, handled, library)
    }

    private var location: LibraryFolder { projects.folders[0] }

    @Test func theOriginalLinksWork() {
        #expect(open("forge://printer").0.tab == .printer)
        #expect(open("forge://projects").0.tab == .projects)
        let (router, handled, _) = open("forge://create/camera")
        #expect(handled)
        #expect(router.tab == .create)
        #expect(router.createCamera == .part)
    }

    @Test func aPrinterLinkSelectsIt() {
        let (router, handled, library) = open("forge://printer/\(printer.id.uuidString)")
        #expect(handled)
        #expect(router.tab == .printer)
        #expect(library.selected?.id == printer.id)
    }

    @Test func aProjectLinkShowsItsPage() {
        let (router, handled, _) = open("forge://library/project/\(location.id.uuidString)/Rail%20Hook")
        #expect(handled)
        #expect(router.tab == .projects)
        #expect(router.project?.lastPathComponent == "Rail Hook")
        #expect(router.project.map { LibraryFolder.path(of: $0) } == LibraryFolder.path(of: location.url.appending(path: "Rail Hook")))
    }

    @Test func aFolderLinkShowsTheLocationOrAFolderInIt() {
        let (whole, handled, _) = open("forge://library/folder/\(location.id.uuidString)")
        #expect(handled)
        #expect(whole.tab == .projects)
        #expect(whole.libraryFilter == .folder(location.id))
        let (inside, _, _) = open("forge://library/folder/\(location.id.uuidString)/Hooks")
        #expect(inside.tab == .projects)
        #expect(inside.libraryLink == .page(.folder(location.url.appending(path: "Hooks"))))
    }

    @Test func aFileLinkShowsItsModelPage() {
        let (router, handled, _) = open("forge://library/file/\(location.id.uuidString)/Hooks/Rail%20Hook.stl")
        #expect(handled)
        #expect(router.tab == .projects)
        guard case .modelPage(.file(let file)) = router.libraryLink else {
            Issue.record("no model page: \(String(describing: router.libraryLink))")
            return
        }
        #expect(file.kind == .model)
        #expect(file.name == "Rail Hook.stl")
    }

    @Test func linksIntoLibraryNeedItsLocationAndAPrintableFile() {
        #expect(!open("forge://library/project/\(UUID().uuidString)/Rail%20Hook").1)
        #expect(!open("forge://library/folder/\(UUID().uuidString)").1)
        #expect(!open("forge://library/file/\(location.id.uuidString)/notes.txt").1)
        #expect(!open("forge://library/file/\(location.id.uuidString)/../key.stl").1)
    }

    @Test func aModelLinkAsksDiscoverForIt() {
        let (router, handled, _) = open("forge://model/thingiverse/763622")
        #expect(handled)
        #expect(router.tab == .discover)
        #expect(router.modelLink == CatalogItem.ID(source: "thingiverse", key: "763622"))
    }

    @Test func aSettingsLinkOpensSettingsAtItsPage() {
        #expect(open("forge://settings").0.settingsLink == AppRouter.SettingsLink(page: nil))
        #expect(open("forge://settings/notifications").0.settingsLink == AppRouter.SettingsLink(page: .notifications))
    }
}
