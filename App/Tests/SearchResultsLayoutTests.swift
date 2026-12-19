// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import PrinterKit
import Testing
@testable import Forge

/// Search's results laid out: the sections' order, the top result, failed sources kept, the
/// printer and help only in scope All, and See All when a source has more.
@Suite("Search's results layout")
struct SearchResultsLayoutTests {
    /// A source that answers every query with the same titles, fails, or says it has more.
    private struct Source: CatalogProvider {
        let source: CatalogSource
        var titles: [String] = []
        var error: CatalogError?
        var more = false
        var capabilities: CatalogCapabilities { [.search] }

        func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
            if let error { throw error }
            let items = titles.map { CatalogItem(id: .init(source: source.id, key: $0.lowercased()), title: $0, license: .unknown) }
            return CatalogPage(items: items, next: more ? CatalogCursor("2") : nil)
        }

        func item(_ key: String) async throws -> CatalogItem { throw CatalogError.notFound }
    }

    private static let featured = CatalogSource(id: .featured, name: "Featured", kind: .curated)
    private static let recent = CatalogSource(id: .recent, name: "Your projects", kind: .personal)
    private static let site = CatalogSource(id: "thingiverse", name: "Thingiverse", kind: .site)
    private static let order: [CatalogSourceID] = [.featured, .recent, "thingiverse"]

    private func groups(_ providers: [any CatalogProvider]) async -> [FederatedSearch.Group] {
        await FederatedSearch(providers: providers).search(CatalogQuery(text: "cube", pageSize: 6)).groups
    }

    private func layout(_ providers: [any CatalogProvider], query: String = "cube", scope: SearchScope = .all,
                        files: [RemoteFile] = [], help: [HelpPage] = []) async -> SearchResultsLayout {
        SearchResultsLayout(query: query, groups: await groups(providers), order: Self.order, scope: scope,
                            printerFiles: files, helpPages: help)
    }

    private static let help = [HelpPage(topic: .printers, markdown: "# Printers\nAdd a cube printer."),
                               HelpPage(topic: .slicing, markdown: "# Slicing\nLayers.")]

    @Test func sectionsFollowTheOrder() async {
        let layout = await layout([
            Source(source: Self.site, titles: ["Cube Stand"]),
            Source(source: Self.recent, titles: ["My Cube"]),
            Source(source: Self.featured, titles: ["Calibration Cube", "Cube Box"]),
        ], files: [RemoteFile(path: "cube.gcode")], help: Self.help)
        #expect(layout.sections == [.top, .library, .source(.featured), .source("thingiverse"), .printerFiles, .help])
        #expect(layout.help.map(\.topic) == [.printers])
    }

    @Test func topResultIsAnExactTitleFirst() async {
        let layout = await layout([Source(source: Self.featured, titles: ["Cube Box", "cube"]),
                                   Source(source: Self.site, titles: ["Cube"])])
        #expect(layout.top?.title == "cube")
        #expect(layout.top?.id.source == .featured)
    }

    @Test func exactMatchFoldsCaseAndAccents() {
        #expect(SearchResultsLayout.folded("Crème Brûlée ") == SearchResultsLayout.folded("creme brulee"))
    }

    @Test func topResultFallsBackToAPrefixThenTheFirstItem() async {
        let prefix = await layout([Source(source: Self.featured, titles: ["A Cube", "Cubes Galore"])])
        #expect(prefix.top?.title == "Cubes Galore")
        let first = await layout([Source(source: Self.featured, titles: ["A Box", "Another Box"]),
                                  Source(source: Self.site, titles: ["Third Box"])])
        #expect(first.top?.title == "A Box")
    }

    @Test func theTopResultIsntRepeatedInItsSection() async {
        let layout = await layout([Source(source: Self.featured, titles: ["Cube", "Cube Box"])])
        #expect(layout.top?.title == "Cube")
        #expect(layout.sources.first?.items.map(\.title) == ["Cube Box"])
    }

    @Test func yourProjectsNeverTakeTheTopResult() async {
        let layout = await layout([Source(source: Self.recent, titles: ["Cube"]), Source(source: Self.site, titles: ["Stand"])])
        #expect(layout.top?.title == "Stand")
        #expect(layout.library.map(\.title) == ["Cube"])
    }

    @Test func failedSourcesKeepTheirSection() async {
        let layout = await layout([Source(source: Self.featured, titles: ["Cube"]), Source(source: Self.site, error: .needsSignIn)])
        #expect(layout.sections == [.top, .source("thingiverse")])
        #expect(layout.sources.first?.error == .needsSignIn)
        #expect(!layout.isEmpty)
    }

    @Test func printerAndHelpOnlyInScopeAll() async {
        let files = [RemoteFile(path: "cube.gcode")]
        let all = await layout([], files: files, help: Self.help)
        #expect(all.sections == [.printerFiles, .help])
        let thingforge = await layout([], scope: .thingforge, files: files, help: Self.help)
        #expect(thingforge.sections.isEmpty)
        #expect(thingforge.isEmpty)
    }

    @Test func seeAllWhenMoreThanFiveOrANextPage() async {
        let six = await layout([Source(source: Self.featured, titles: ["Box 1", "Box 2", "Box 3", "Box 4", "Box 5", "Box 6"]),
                                Source(source: Self.site, titles: ["Plate"], more: true)],
                               query: "zzz")
        #expect(six.sources.map(\.seeAll) == [true, true])
        #expect(six.sources[0].items.count == SearchResultsLayout.perSource)
        let five = await layout([Source(source: Self.featured, titles: ["Box 1", "Box 2", "Box 3", "Box 4", "Box 5"])], query: "zzz")
        #expect(five.sources.map(\.seeAll) == [false])
    }

    @Test func printerFilesSeeAllPastFive() async {
        let files = (1...6).map { RemoteFile(path: "cube_\($0).gcode") }
        let layout = await layout([], files: files)
        #expect(layout.printerFiles.count == SearchResultsLayout.perSource)
        #expect(layout.printerSeeAll)
    }
}
