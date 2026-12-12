// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import CatalogKitApple
import Foundation
import Testing
@testable import Forge

/// Other sites in Discover (forge D-59) and hiding (forge `docs/content-policy.md`), with no
/// network: sites come from a config, tokens from memory.
@Suite("Discover sites") @MainActor
struct DiscoverSitesTests {
    private func defaults() -> UserDefaults {
        let name = "discover-sites-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func noClientIDsMeansNoSites() {
        let sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(), defaults: defaults())
        #expect(sites.sites.isEmpty)
        #expect(sites.providers.isEmpty)
    }

    @Test func aConfiguredSiteJoinsOnlyOnceTurnedOn() {
        let config = CatalogSiteConfig(thingiverse: SiteApp(clientID: "tv", redirect: CatalogSiteConfig.redirect(ThingiverseProvider.id)))
        let store = defaults()
        let sites = DiscoverSites(config: config, tokens: MemorySiteTokenStore(), defaults: store)
        #expect(sites.sites.map(\.name) == ["Thingiverse"])
        #expect(sites.providers.isEmpty, "off until the person signs in")

        store.set(["thingiverse"], forKey: "discover.sites.on")
        let after = DiscoverSites(config: config, tokens: MemorySiteTokenStore(), defaults: store)
        #expect(after.providers.map(\.source.id) == [ThingiverseProvider.id])
    }

    @Test func hidingFiltersAndPersistsAndUndoes() {
        let store = defaults()
        let sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(), defaults: store)
        var changes = 0
        sites.onChange = { changes += 1 }
        let tug = CatalogItem(id: .init(source: "thingiverse", key: "7"), title: "Tug", creator: CatalogCreator(name: "boatfan"), license: .unknown)
        let raft = CatalogItem(id: .init(source: "thingiverse", key: "8"), title: "Raft", creator: CatalogCreator(name: "boatfan"), license: .unknown)

        sites.hide(tug)
        #expect(!sites.filter.allows(tug) && sites.filter.allows(raft))
        sites.hideCreator(of: raft, sourceName: "Thingiverse")
        #expect(!sites.filter.allows(raft))
        #expect(changes == 2)

        let reopened = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(), defaults: store)
        #expect(reopened.hidden.items.map(\.title) == ["Tug"])
        #expect(reopened.hidden.creators.map(\.name) == ["boatfan"])

        reopened.unhide(creator: "thingiverse:boatfan")
        reopened.unhide(item: tug.id)
        #expect(reopened.filter.allows(tug) && reopened.filter.allows(raft))
    }

    @Test func thePolicyAppliesToThingforgesOwnSourcesToo() {
        let sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(), defaults: defaults())
        #expect(sites.filter.blockedFlags == [.adult, .paid])
        #expect(!sites.filter.allows(CatalogQuery(text: "auto sear")))
    }

    @Test func turningASiteOnRebuildsTheCatalogue() async {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        let own = model.catalog.sources.map(\.id)
        let tv = ThingiverseProvider(app: SiteApp(clientID: "tv", redirect: CatalogSiteConfig.redirect(ThingiverseProvider.id)), tokens: MemorySiteTokenStore())
        model.setSites([tv], filter: CatalogContentFilter(blockedFlags: [.adult, .paid]))
        #expect(model.catalog.sources.map(\.id) == own + [ThingiverseProvider.id])
        #expect(model.catalog.search.filter.blockedFlags.contains(.paid))
        let results = await model.catalog.search.search(CatalogQuery(text: "benchy"))
        #expect(results.groups.first { $0.id == ThingiverseProvider.id }?.error == .needsSignIn)
    }

    @Test func searchScopesPickTheirSources() {
        let own = CatalogSource(id: .originals, name: "Originals", kind: .original)
        let mmf = CatalogSource(id: MyMiniFactoryProvider.id, name: "MyMiniFactory", kind: .site)
        let tv = CatalogSource(id: ThingiverseProvider.id, name: "Thingiverse", kind: .site)
        #expect([own, mmf, tv].filter(SearchView.Scope.all.includes) == [own, mmf, tv])
        #expect([own, mmf, tv].filter(SearchView.Scope.thingforge.includes) == [own])
        #expect([own, mmf, tv].filter(SearchView.Scope.site(ThingiverseProvider.id).includes) == [tv])
    }
}
