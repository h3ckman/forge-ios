// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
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
