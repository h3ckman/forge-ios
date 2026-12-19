// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import Testing
@testable import Forge

/// Discover's home phase: loading, the content with a note per failed source in the sources'
/// order, and offline, failed or empty when there's nothing to show.
@Suite("Discover's home phase")
struct DiscoverHomePhaseTests {
    private static let sources = [
        CatalogSource(id: .featured, name: "Featured", kind: .curated),
        CatalogSource(id: .originals, name: "Thingforge Originals", kind: .original),
        CatalogSource(id: "myminifactory", name: "MyMiniFactory", kind: .site),
        CatalogSource(id: "thingiverse", name: "Thingiverse", kind: .site),
    ]

    private func phase(loaded: Bool = true, content: Bool, failures: [CatalogSourceID: CatalogError] = [:],
                       offersSites: Bool = false) -> DiscoverHomePhase {
        DiscoverHomePhase(isLoaded: loaded, hasContent: content, failures: failures, sources: Self.sources, offersSites: offersSites)
    }

    @Test func loadingUntilTheHomeHasLoaded() {
        #expect(phase(loaded: false, content: false) == .loading)
        #expect(phase(loaded: false, content: true, failures: ["thingiverse": .timedOut]) == .loading)
    }

    @Test func contentWithNoFailuresHasNoNotes() {
        #expect(phase(content: true) == .content(notes: []))
    }

    @Test func notesFollowTheSourcesOrder() {
        let result = phase(content: true, failures: ["thingiverse": .timedOut, .featured: .unavailable("gone"), "myminifactory": .needsSignIn])
        #expect(result.notes.map(\.source) == [.featured, "myminifactory", "thingiverse"])
        #expect(result.notes.map(\.name) == ["Featured", "MyMiniFactory", "Thingiverse"])
    }

    @Test func aSourceTheCatalogNoLongerListsComesLast() {
        let result = phase(content: true, failures: ["printables": .timedOut, "thingiverse": .timedOut])
        #expect(result.notes.map(\.source) == ["thingiverse", "printables"])
    }

    @Test func needsSignInOffersSignIn() {
        let notes = phase(content: true, failures: ["myminifactory": .needsSignIn, "thingiverse": .timedOut]).notes
        #expect(notes.map(\.offersSignIn) == [true, false])
        #expect(notes[0].explanation == "Sign in to MyMiniFactory again to see its models here.")
        #expect(notes[1].explanation == "Thingiverse didn't answer in time.")
    }

    @Test func nothingAndConnectionFailuresIsOffline() {
        #expect(phase(content: false, failures: ["thingiverse": .timedOut, .featured: .unavailable("offline")]) == .offline)
    }

    @Test func nothingAndARefusalIsFailed() {
        let result = phase(content: false, failures: ["myminifactory": .rateLimited(retryAfter: 60), "thingiverse": .timedOut])
        #expect(result == .failed(explanation: "MyMiniFactory asked us to slow down. Try again in a minute."))
    }

    @Test func nothingAndNoFailuresIsEmpty() {
        #expect(phase(content: false) == .empty(offersSignIn: false))
        #expect(phase(content: false, offersSites: true) == .empty(offersSignIn: true))
    }

    @Test func explanationsForEveryFailure() {
        #expect(CatalogError.notFound.explained(source: "Thingiverse") == "Thingiverse couldn't load right now.")
        #expect(CatalogError.unsupported.explained(source: "Thingiverse") == "Thingiverse couldn't load right now.")
        #expect(CatalogError.unavailable("x").explained(source: "Thingiverse") == "Thingiverse couldn't load right now.")
    }

    @Test @MainActor func aHomeWithOnlyThingforgesOwnHasContent() async {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        #expect(DiscoverHomePhase(model: model) == .loading)
        await model.load()
        #expect(DiscoverHomePhase(model: model) == .content(notes: []))
    }
}

/// `DiscoverModel` keeps the sources whose home failed, beside the content that loaded.
@Suite("Discover model failures") @MainActor
struct DiscoverModelFailuresTests {
    @Test func aSiteThatTimesOutIsRecordedAndClearedOnceItAnswers() async {
        let site = FlakySite()
        let model = DiscoverModel(savedFile: nil, projects: { [] }, sites: [site])
        await model.load()
        #expect(model.failures[site.source.id] == .timedOut)
        #expect(model.shelves.featured != nil)
        #expect(model.shelves.originals != nil)

        await site.answers.set(true)
        await model.load()
        #expect(model.failures.isEmpty)
        #expect(model.shelves.sites.map(\.title) == ["New on Flaky"])
    }
}

/// A signed-in site whose home times out until it's told to answer; modeled on
/// `DiscoverSnapshotTests`' `FakeSite`.
struct FlakySite: CatalogProvider {
    actor Answers {
        private(set) var isOn = false
        func set(_ on: Bool) { isOn = on }
    }

    let source = CatalogSource(id: "flaky", name: "Flaky", kind: .site)
    let answers = Answers()
    var capabilities: CatalogCapabilities { [.home, .search, .browse, .network] }

    private var items: [CatalogItem] {
        ["Desk Hook", "Cable Clip"].map { title in
            CatalogItem(id: .init(source: source.id, key: title.lowercased()), title: title, creator: CatalogCreator(name: "Maker"),
                        license: CatalogLicense(id: "CC BY", name: "CC BY"),
                        images: [CatalogImage(url: URL(string: "https://example.invalid/\(title.count).jpg")!)])
        }
    }

    func home() async throws -> CatalogHome {
        guard await answers.isOn else { throw CatalogError.timedOut }
        return CatalogHome(sections: [
            CatalogSection(id: "flaky.featured", source: source.id, title: "Featured on Flaky", items: items,
                           seeAll: CatalogQuery(collection: "featured")),
            CatalogSection(id: "flaky.new", source: source.id, title: "New on Flaky", items: items, seeAll: CatalogQuery(sort: .newest)),
        ])
    }

    func items(matching query: CatalogQuery, after cursor: CatalogCursor?) async throws -> CatalogPage {
        CatalogPage(items: items)
    }

    func item(_ key: String) async throws -> CatalogItem {
        guard let item = items.first(where: { $0.id.key == key }) else { throw CatalogError.notFound }
        return item
    }
}
