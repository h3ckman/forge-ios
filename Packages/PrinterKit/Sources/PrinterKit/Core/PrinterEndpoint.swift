// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Where a printer host lives, from whatever the person typed: `forge-pi.local`,
/// `http://forge-pi.local:7125`, `ws://forge-pi.local/websocket`,
/// `https://octopi.example.ts.net`. The WebSocket and HTTP URLs are derived from one
/// base, so uploads go to the same host the socket talks to.
public struct PrinterEndpoint: Sendable, Equatable {
    /// The HTTP(S) base, without a trailing slash: `http://forge-pi.local:7125`.
    public let baseURL: URL

    /// Socket paths people paste along with the host; they're dropped from the base.
    static let socketSuffixes = ["/sockjs/websocket", "/sockjs", "/websocket"]

    public init(_ string: String) throws {
        var text = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "http://" + text }
        guard let url = URL(string: text) else { throw PrinterError.invalidURL(string) }
        try self.init(url: url)
    }

    public init(url: URL) throws {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(),
              let host = components.host, !host.isEmpty
        else { throw PrinterError.invalidURL(url.absoluteString) }

        switch scheme {
        case "http", "ws": components.scheme = "http"
        case "https", "wss": components.scheme = "https"
        default: throw PrinterError.invalidURL(url.absoluteString)
        }

        var path = components.path
        while path.hasSuffix("/") { path.removeLast() }
        for suffix in Self.socketSuffixes where path.hasSuffix(suffix) {
            path.removeLast(suffix.count)
            break
        }
        components.path = path
        components.query = nil
        components.fragment = nil
        guard let base = components.url else { throw PrinterError.invalidURL(url.absoluteString) }
        self.baseURL = base
    }

    /// `ws(s)://host[:port][/prefix]<path>`, e.g. `path: "/websocket"`.
    public func webSocketURL(path: String) -> URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.scheme = components.scheme == "https" ? "wss" : "ws"
        components.path += path.hasPrefix("/") ? path : "/" + path
        return components.url!
    }

    /// An HTTP endpoint under the base, e.g. `/server/files/upload`. The path is
    /// taken as already percent-encoded (`encodePathSegments`), and a query
    /// (`"?recursive=true"`) may follow it.
    public func httpURL(path: String) -> URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        var path = path.hasPrefix("/") ? path : "/" + path
        if let mark = path.firstIndex(of: "?") {
            components.percentEncodedQuery = String(path[path.index(after: mark)...])
            path = String(path[..<mark])
        }
        components.percentEncodedPath += path
        return components.url!
    }
}
