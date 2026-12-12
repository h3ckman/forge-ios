// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// What every site provider shares (forge D-59): the person's own sign-in, held by the app;
// requests straight from the device to the site; no keys or secrets in the app.

/// A site the person signs in to (forge D-59): the page to open, finishing from the callback,
/// and signing out. The app offers these in Settings › Discover › Sources.
public protocol SiteCatalogProvider: CatalogProvider {
    var signIn: SiteSignIn { get }
    func completeSignIn(callback: URL, state: String) async throws
    func signOut() async
}

/// Sends one request. Tests pass recorded responses; the app passes `URLSessionCatalogHTTP`.
public protocol CatalogHTTP: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// URLSession with an ephemeral configuration: no cookies, cache or credentials on disk.
public struct URLSessionCatalogHTTP: CatalogHTTP {
    private let session: URLSession
    public init(session: URLSession = URLSession(configuration: .ephemeral)) { self.session = session }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }
}

/// A person's access to one site, from signing in there.
public struct SiteToken: Codable, Hashable, Sendable {
    public var accessToken: String
    public var expires: Date?
    public var refreshToken: String?

    public init(accessToken: String, expires: Date? = nil, refreshToken: String? = nil) {
        self.accessToken = accessToken
        self.expires = expires
        self.refreshToken = refreshToken
    }

    /// Expired, or about to: a minute's margin so a request doesn't start with a dying token.
    public func isExpired(at now: Date) -> Bool {
        guard let expires else { return false }
        return expires.timeIntervalSince(now) < 60
    }
}

/// Where the app keeps each site's token: the Keychain on Apple platforms (`CatalogKitApple`).
public protocol SiteTokenStore: Sendable {
    func token(for source: CatalogSourceID) async -> SiteToken?
    func setToken(_ token: SiteToken?, for source: CatalogSourceID) async
}

/// Tokens in memory, for tests and previews.
public actor MemorySiteTokenStore: SiteTokenStore {
    private var tokens: [CatalogSourceID: SiteToken]
    public init(_ tokens: [CatalogSourceID: SiteToken] = [:]) { self.tokens = tokens }
    public func token(for source: CatalogSourceID) -> SiteToken? { tokens[source] }
    public func setToken(_ token: SiteToken?, for source: CatalogSourceID) { tokens[source] = token }
}

/// Thingforge's registration with a site: public values only. A client secret never goes here
/// (forge D-59): where a site's sign-in needs one, a token broker holds it.
public struct SiteApp: Hashable, Sendable {
    public var clientID: String
    /// MyMiniFactory's key for its mobile login, if MyMiniFactory confirms it may ship.
    public var clientKey: String?
    /// Where the site sends the person back: `app.thingforge://oauth/<site>`.
    public var redirect: URL
    /// A token broker (the person's hub, or Thingforge's hosted one) for sites whose sign-in
    /// needs the client secret; nil signs in without one.
    public var broker: URL?

    public init(clientID: String, clientKey: String? = nil, redirect: URL, broker: URL? = nil) {
        self.clientID = clientID
        self.clientKey = clientKey
        self.redirect = redirect
        self.broker = broker
    }
}

public enum SiteSignInError: Error, Hashable, Sendable {
    /// The callback didn't come from the sign-in we started.
    case stateMismatch
    /// The person said no, or the site refused; the site's words.
    case refused(String)
    /// The callback had no token or code.
    case malformedCallback
    /// The token answer wasn't one we can read: its shape (type, size, top-level keys), never its values.
    case unexpectedAnswer(String)
}

/// The sign-in steps that need no platform UI: the page to open and reading where it sends the
/// person back. The app opens the page with `ASWebAuthenticationSession` (`CatalogKitApple`).
public struct SiteSignIn: Sendable {
    public enum Flow: Sendable, Hashable {
        /// The token comes back in the callback's fragment; no secret anywhere.
        case implicit
        /// A code comes back; a broker swaps it for a token.
        case code(broker: URL)
    }

    public var source: CatalogSourceID
    public var authorize: URL
    public var app: SiteApp
    public var flow: Flow

    public init(source: CatalogSourceID, authorize: URL, app: SiteApp) {
        self.source = source
        self.authorize = authorize
        self.app = app
        self.flow = app.broker.map { .code(broker: $0) } ?? .implicit
    }

    /// The site's sign-in page for this attempt.
    public func url(state: String) -> URL {
        var components = URLComponents(url: authorize, resolvingAgainstBaseURL: false)!
        let responseType: String = if case .code = flow { "code" } else { "token" }
        components.queryItems = (components.queryItems ?? []) + [
            URLQueryItem(name: "client_id", value: app.clientID),
            URLQueryItem(name: "redirect_uri", value: app.redirect.absoluteString),
            URLQueryItem(name: "response_type", value: responseType),
            URLQueryItem(name: "state", value: state),
        ]
        return components.url!
    }

    /// Reads the callback: values come in the fragment (implicit) or the query (code, errors).
    public static func parameters(of callback: URL) -> [String: String] {
        var values: [String: String] = [:]
        let components = URLComponents(url: callback, resolvingAgainstBaseURL: false)
        for item in components?.queryItems ?? [] { values[item.name] = item.value ?? "" }
        if let fragment = components?.fragment {
            var parsed = URLComponents()
            parsed.percentEncodedQuery = fragment
            for item in parsed.queryItems ?? [] { values[item.name] = item.value ?? "" }
        }
        return values
    }

    /// The token from an implicit callback.
    public func token(from callback: URL, state: String, now: Date = Date()) throws -> SiteToken {
        let values = try checked(callback, state: state)
        guard let access = values["access_token"], !access.isEmpty else { throw SiteSignInError.malformedCallback }
        let expires = values["expires_in"].flatMap(Double.init).map { now.addingTimeInterval($0) }
        return SiteToken(accessToken: access, expires: expires)
    }

    /// The code from a code-flow callback, for the broker.
    public func code(from callback: URL, state: String) throws -> String {
        let values = try checked(callback, state: state)
        guard let code = values["code"], !code.isEmpty else { throw SiteSignInError.malformedCallback }
        return code
    }

    /// Swaps a code for a token at the broker: `POST <broker>/v1/oauth/<source>/token` with the
    /// code and redirect; it answers like an OAuth token endpoint. It keeps nothing (D-59).
    public func exchange(code: String, http: any CatalogHTTP, now: Date = Date()) async throws -> SiteToken {
        guard case .code(let broker) = flow else { throw SiteSignInError.malformedCallback }
        var request = URLRequest(url: broker.appendingPathComponent("v1/oauth/\(source.rawValue)/token"))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = SiteRequest.form(["code": code, "redirect_uri": app.redirect.absoluteString])
        let (data, response) = try await http.send(request)
        try SiteRequest.check(response, data: data, site: "The sign-in helper")
        return try SiteRequest.oauthToken(data, now: now)
    }

    private func checked(_ callback: URL, state: String) throws -> [String: String] {
        let values = Self.parameters(of: callback)
        if let error = values["error"] { throw SiteSignInError.refused(values["error_description"] ?? error) }
        guard values["state"] == state else { throw SiteSignInError.stateMismatch }
        return values
    }
}

/// Request plumbing shared by the site providers.
enum SiteRequest {
    static func form(_ values: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return Data(values.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&").utf8)
    }

    /// Turns HTTP failures into the catalogue's errors, in words people can read.
    static func check(_ response: HTTPURLResponse, data: Data, site: String) throws {
        switch response.statusCode {
        case 200..<300: return
        case 401, 403: throw CatalogError.needsSignIn
        case 404: throw CatalogError.notFound
        case 429:
            let retry = response.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init)
            throw CatalogError.rateLimited(retryAfter: retry)
        default: throw CatalogError.unavailable("\(site) didn't answer (HTTP \(response.statusCode)).")
        }
    }

    static func oauthToken(_ data: Data, now: Date) throws -> SiteToken {
        struct Answer: Decodable {
            var access_token: String
            var expires_in: Double?
            var refresh_token: String?
        }
        struct Refusal: Decodable {
            var error: String?
            var error_description: String?
            var message: String?
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else {
            if String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) == "null" {
                throw SiteSignInError.refused("no token")
            }
            // Some sites answer a refused sign-in with 200 and an error body instead of a token.
            let refusal = try? JSONDecoder().decode(Refusal.self, from: data)
            if let words = refusal?.error_description ?? refusal?.message ?? refusal?.error { throw SiteSignInError.refused(words) }
            let json = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
            // A bare JSON string is the token itself.
            if let token = json as? String, !token.isEmpty { return SiteToken(accessToken: token, expires: nil) }
            if let first = (json as? [Any])?.first, let item = try? JSONSerialization.data(withJSONObject: first),
               let answer = try? JSONDecoder().decode(Answer.self, from: item) {
                return SiteToken(accessToken: answer.access_token, expires: answer.expires_in.map { now.addingTimeInterval($0) },
                                 refreshToken: answer.refresh_token)
            }
            let shape = switch json {
            case let object as [String: Any]: "object with keys \(object.keys.sorted())"
            case let array as [Any]: "array of \(array.count)"
            case .some(let other): "\(type(of: other))"
            case nil: "not JSON (\(data.count) bytes, starts \(data.prefix(1).first.map { String(UnicodeScalar($0)) } ?? ""))"
            }
            throw SiteSignInError.unexpectedAnswer(shape)
        }
        return SiteToken(accessToken: answer.access_token, expires: answer.expires_in.map { now.addingTimeInterval($0) },
                         refreshToken: answer.refresh_token)
    }

    /// A size written by people ("70x70x150", "48 x 46 x 57 mm", "6.3 6.8 6.3 cm"), in millimetres.
    /// Three numbers or nothing; no unit means millimetres.
    static func dimensions(_ text: String?) -> Dimensions? {
        guard let text = text?.lowercased(), !text.isEmpty else { return nil }
        let numbers = text.replacingOccurrences(of: ",", with: ".")
            .split { !($0.isNumber || $0 == ".") }
            .compactMap { Double($0) }
        guard numbers.count == 3, numbers.allSatisfy({ $0 > 0 }) else { return nil }
        let scale: Double = if text.contains("cm") { 10 } else if text.contains("in") || text.contains("\"") { 25.4 } else { 1 }
        return Dimensions(x: numbers[0] * scale, y: numbers[1] * scale, z: numbers[2] * scale)
    }

    static func date(_ text: String?) -> Date? {
        guard let text else { return nil }
        let full = ISO8601DateFormatter()
        if let date = full.date(from: text) { return date }
        full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = full.date(from: text) { return date }
        let plain = DateFormatter()
        plain.locale = Locale(identifier: "en_US_POSIX")
        plain.timeZone = TimeZone(identifier: "UTC")
        plain.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return plain.date(from: text)
    }

    /// Files Thingforge downloads: models, G-code, and zip archives it unpacks. Readmes and
    /// images stay on the site's page.
    static let printable: Set<String> = ["stl", "3mf", "obj", "step", "stp", "gcode", "zip"]

    /// Documents worth a link on the model page, such as assembly guides.
    static let documents: Set<String> = ["pdf", "txt", "md", "rtf", "doc", "docx", "odt", "html", "htm"]

    /// "Benchy.STL" → "stl"; download links often end in `/download`, so the name decides.
    static func fileExtension(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        return name[name.index(after: dot)...].lowercased()
    }

    /// Sites have no field for it; makers say it in the title or a tag.
    static func isPresupported(title: String, tags: [String]) -> Bool {
        let text = ([title] + tags).joined(separator: " ").lowercased()
        return ["presupported", "pre-supported", "pre supported"].contains { text.contains($0) }
    }

    static func url(_ text: String?) -> URL? {
        guard let text, !text.isEmpty else { return nil }
        return URL(string: text)
    }
}

/// Sites' own category names onto the shared vocabulary (forge `catalog/categories.json`), by
/// the words in them. Unmatched names map to nothing; the item still shows in search.
public enum SiteCategories {
    static let words: [(String, [String])] = [
        ("calibration", ["calibration", "test", "tests", "benchmark"]),
        ("parts", ["parts", "replacement", "spare", "engineering", "mechanical", "automotive", "printer"]),
        ("household", ["household", "home", "kitchen", "garden", "decor", "organization", "storage", "office"]),
        ("tools", ["tools", "tool", "workshop"]),
        ("gadgets", ["gadgets", "gadget", "electronics", "phone", "computer", "accessories"]),
        ("toys-and-games", ["toys", "toy", "games", "game", "gaming", "tabletop", "puzzles", "miniatures", "wargaming"]),
        ("learning", ["learning", "education", "science", "math", "biology", "physics", "chemistry", "maps"]),
        ("art", ["art", "sculpture", "sculptures", "scans", "replicas", "historical"]),
        ("hobby", ["hobby", "cosplay", "costume", "music", "rc", "drones", "sport", "outdoor"]),
        ("fashion", ["fashion", "jewelry", "jewellery", "wearable", "wearables", "accessory"]),
    ]

    public static func ids(for names: [String]) -> [String] {
        var ids: [String] = []
        for name in names {
            let tokens = Set(name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
            for (id, list) in words where !ids.contains(id) && !tokens.isDisjoint(with: list) { ids.append(id) }
        }
        return ids
    }
}

/// Decodes a value that sites send as a number in one place and a string in another.
struct LooseString: Decodable, Hashable {
    var value: String
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let int = try? container.decode(Int.self) { value = String(int) }
        else if let double = try? container.decode(Double.self) { value = String(double) }
        else if let bool = try? container.decode(Bool.self) { value = String(bool) }
        else { value = try container.decode(String.self) }
    }
}

/// A tag as a plain string or `{ "name": … }`.
struct LooseTag: Decodable, Hashable {
    var name: String
    init(from decoder: any Decoder) throws {
        if let text = try? decoder.singleValueContainer().decode(String.self) { name = text; return }
        struct Named: Decodable { var name: String? ; var tag: String? }
        let named = try Named(from: decoder)
        name = named.name ?? named.tag ?? ""
    }
}

/// Any JSON value, read and dropped: for lists where only the count matters.
struct Ignored: Decodable {
    init(from decoder: any Decoder) throws {}
}
