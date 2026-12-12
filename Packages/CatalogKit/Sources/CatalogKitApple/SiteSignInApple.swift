// SPDX-License-Identifier: MPL-2.0
import CatalogKit
import Foundation

/// Whether this platform has the Keychain store and the web sign-in. Also gives the module a
/// symbol on platforms where everything else compiles away.
public let hasAppleSiteSignIn: Bool = {
    #if canImport(AuthenticationServices) && canImport(Security)
    true
    #else
    false
    #endif
}()

/// Thingforge's registrations with the sites, from the app's Info.plist, which takes them from
/// the gitignored `Config/Catalog.local.xcconfig` (forge `docs/guides/catalogue-sources.md`).
/// A site without a client ID isn't offered at all (forge D-59).
public struct CatalogSiteConfig: Hashable, Sendable {
    public var myMiniFactory: SiteApp?
    public var thingiverse: SiteApp?

    public init(myMiniFactory: SiteApp? = nil, thingiverse: SiteApp? = nil) {
        self.myMiniFactory = myMiniFactory
        self.thingiverse = thingiverse
    }

    public static func redirect(_ site: CatalogSourceID) -> URL { URL(string: "app.thingforge://oauth/\(site.rawValue)")! }

    public init(info: [String: Any]) {
        func value(_ key: String) -> String? {
            guard let text = (info[key] as? String)?.trimmingCharacters(in: .whitespaces), !text.isEmpty, !text.hasPrefix("$(") else { return nil }
            return text
        }
        let broker = value("ThingforgeCatalogBroker").flatMap(URL.init(string:))
        myMiniFactory = value("ThingforgeMyMiniFactoryClientID").map {
            SiteApp(clientID: $0, clientKey: value("ThingforgeMyMiniFactoryClientKey"), redirect: Self.redirect(MyMiniFactoryProvider.id))
        }
        thingiverse = value("ThingforgeThingiverseClientID").map {
            SiteApp(clientID: $0, redirect: Self.redirect(ThingiverseProvider.id), broker: broker)
        }
    }

    public static var main: CatalogSiteConfig { CatalogSiteConfig(info: Bundle.main.infoDictionary ?? [:]) }
}

#if canImport(Security)
import Security

/// Site tokens in the Keychain, one generic password per site; readable only while the device
/// is unlocked, never synced or restored to another device.
public struct KeychainSiteTokenStore: SiteTokenStore {
    public let service: String
    public init(service: String = "app.thingforge.catalog.tokens") { self.service = service }

    private func query(_ source: CatalogSourceID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: source.rawValue, kSecAttrSynchronizable as String: kCFBooleanFalse!]
    }

    public func token(for source: CatalogSourceID) async -> SiteToken? {
        var q = query(source)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(SiteToken.self, from: data)
    }

    public func setToken(_ token: SiteToken?, for source: CatalogSourceID) async {
        SecItemDelete(query(source) as CFDictionary)
        guard let token, let data = try? JSONEncoder().encode(token) else { return }
        var q = query(source)
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
#endif

#if canImport(AuthenticationServices)
import AuthenticationServices

/// Opens a site's sign-in page in the system's web sign-in sheet and returns where the site sent
/// the person back. The site's own page handles the password; Thingforge never sees it.
@MainActor
public final class WebSiteSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let anchor: @MainActor () -> ASPresentationAnchor

    public init(anchor: @escaping @MainActor () -> ASPresentationAnchor) { self.anchor = anchor }

    public nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated { anchor() }
    }

    /// Runs the sign-in and returns the callback URL with a fresh `state`.
    public func run(_ signIn: SiteSignIn) async throws -> (callback: URL, state: String) {
        let state = UUID().uuidString
        let scheme = signIn.app.redirect.scheme ?? "app.thingforge"
        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: signIn.url(state: state), callbackURLScheme: scheme) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? SiteSignInError.malformedCallback) }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }
        return (callback, state)
    }
}
#endif
