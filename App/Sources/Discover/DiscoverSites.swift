// SPDX-License-Identifier: AGPL-3.0-only
import AuthenticationServices
import CatalogKit
import CatalogKitApple
import Foundation
import Observation
import SwiftUI
import UIKit

/// Other sites in Discover and Search, each through the person's own sign-in (forge D-59), and
/// what the person hid (forge `docs/content-policy.md`). A site is offered only when this build
/// has Thingforge's client ID for it (`Config/Catalog.local.xcconfig`); it joins the catalogue
/// only once the person turns it on in Settings › Discover › Sources by signing in.
@MainActor @Observable
final class DiscoverSites {
    static let shared = DiscoverSites()

    struct Site: Identifiable {
        let provider: any SiteCatalogProvider
        var id: CatalogSourceID { provider.source.id }
        var name: String { provider.source.name }
        var homepage: URL? { provider.source.homepage }
    }

    /// A model or a creator the person hid; undone in Settings › Discover › Hidden.
    struct Hidden: Codable, Equatable {
        struct Item: Codable, Equatable, Identifiable {
            var id: CatalogItem.ID
            var title: String
        }
        struct Creator: Codable, Equatable, Identifiable {
            var key: String
            var name: String
            var source: String
            var id: String { key }
        }
        var items: [Item] = []
        var creators: [Creator] = []
    }

    /// Sites to browse in the browser, then share a model back to Thingforge (D-33 stage 1).
    static let linkOut: [(name: String, url: URL)] = [
        ("MyMiniFactory", URL(string: "https://www.myminifactory.com")!),
        ("Thingiverse", URL(string: "https://www.thingiverse.com")!),
        ("Printables", URL(string: "https://www.printables.com")!),
        ("Cults3D", URL(string: "https://cults3d.com")!),
        ("MakerWorld", URL(string: "https://makerworld.com")!),
    ]

    let sites: [Site]
    private(set) var on: Set<CatalogSourceID>
    private(set) var hidden: Hidden
    private let policy: CatalogContentFilter
    private let cache: CatalogCache
    private let defaults: UserDefaults
    /// Told when the sources or the filter change; Discover rebuilds its catalogue.
    @ObservationIgnored var onChange: (@MainActor () -> Void)?

    private static let onKey = "discover.sites.on"
    private static let hiddenKey = "discover.hidden"

    init(config: CatalogSiteConfig = .main, tokens: any SiteTokenStore = KeychainSiteTokenStore(), defaults: UserDefaults = .standard) {
        self.defaults = defaults
        policy = (try? CatalogContentFilter.bundled()) ?? CatalogContentFilter(blockedFlags: [.adult, .paid])
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("Discover/sites")
        cache = CatalogCache(directory: folder)
        var sites: [Site] = []
        if let app = config.myMiniFactory {
            sites.append(Site(provider: MyMiniFactoryProvider(app: app, tokens: tokens, device: Self.device)))
        }
        if let app = config.thingiverse {
            sites.append(Site(provider: ThingiverseProvider(app: app, tokens: tokens)))
        }
        self.sites = sites
        on = Set((defaults.stringArray(forKey: Self.onKey) ?? []).map(CatalogSourceID.init(rawValue:)))
        hidden = defaults.data(forKey: Self.hiddenKey).flatMap { try? JSONDecoder().decode(Hidden.self, from: $0) } ?? Hidden()
    }

    /// The turned-on sites, for the catalogue, after Thingforge's own sources.
    var providers: [any CatalogProvider] {
        sites.filter { on.contains($0.id) }.map { CachingProvider($0.provider, cache: cache) }
    }

    /// The content policy plus what the person hid.
    var filter: CatalogContentFilter {
        var filter = policy
        filter.blockedItems.formUnion(hidden.items.map(\.id))
        filter.blockedCreators.formUnion(hidden.creators.map(\.key))
        return filter
    }

    func isOn(_ site: Site) -> Bool { on.contains(site.id) }

    func isSignedIn(_ site: Site) async -> Bool { await site.provider.status == .ready }

    /// Opens the site's own sign-in page; on success the site joins Discover and Search.
    func signIn(_ site: Site, using session: WebAuthenticationSession) async throws {
        let state = UUID().uuidString
        let redirect = site.provider.signIn.app.redirect
        let callback = try await session.authenticate(using: site.provider.signIn.url(state: state), callbackURLScheme: redirect.scheme ?? "app.thingforge",
                                                      preferredBrowserSession: .shared)
        try await site.provider.completeSignIn(callback: callback, state: state)
        on.insert(site.id)
        saveOn()
    }

    /// Forgets the token; the site leaves Discover and Search.
    func signOut(_ site: Site) async {
        await site.provider.signOut()
        on.remove(site.id)
        saveOn()
    }

    func hide(_ item: CatalogItem) {
        guard !hidden.items.contains(where: { $0.id == item.id }) else { return }
        hidden.items.append(.init(id: item.id, title: item.title))
        saveHidden()
    }

    func hideCreator(of item: CatalogItem, sourceName: String) {
        guard let key = CatalogContentFilter.creatorKey(item), let creator = item.creator,
              !hidden.creators.contains(where: { $0.key == key }) else { return }
        hidden.creators.append(.init(key: key, name: creator.name, source: sourceName))
        saveHidden()
    }

    func unhide(item id: CatalogItem.ID) {
        hidden.items.removeAll { $0.id == id }
        saveHidden()
    }

    func unhide(creator key: String) {
        hidden.creators.removeAll { $0.key == key }
        saveHidden()
    }

    private func saveOn() {
        defaults.set(on.map(\.rawValue).sorted(), forKey: Self.onKey)
        onChange?()
    }

    private func saveHidden() {
        defaults.set(try? JSONEncoder().encode(hidden), forKey: Self.hiddenKey)
        onChange?()
    }

    /// What MyMiniFactory's mobile login asks about the device: an id only this app sees.
    private static var device: MyMiniFactoryProvider.Device {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        return MyMiniFactoryProvider.Device(
            deviceID: UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString,
            model: UIDevice.current.model, locale: Locale.current.identifier,
            userAgent: "Thingforge/\(version) (\(UIDevice.current.systemName) \(UIDevice.current.systemVersion))"
        )
    }
}
