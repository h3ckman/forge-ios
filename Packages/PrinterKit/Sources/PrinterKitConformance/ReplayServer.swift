// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// Plays the host's side of a `RecordedSession`, as both the socket `Transport` and
/// the `HTTPClient`. Records everything the connector sends. Nothing leaves the process.
public actor ReplayServer: Transport, HTTPClient {
    public enum Traffic: Sendable, Equatable {
        case open(TransportRequest)
        case frame(String)
        case http(HTTPRequest)

        /// The traffic as text, for searching (`M112`…).
        public var text: String {
            switch self {
            case .open(let request): request.url.absoluteString
            case .frame(let text): text
            case .http(let request): "\(request.method) \(request.url.absoluteString) " + String(decoding: request.body, as: UTF8.self)
            }
        }
    }

    public let session: RecordedSession
    public private(set) var traffic: [Traffic] = []
    public private(set) var unmatchedHTTP: [HTTPRequest] = []
    private var connections: [ReplayConnection] = []
    /// Fail this many upcoming socket opens.
    private var failNextOpens = 0
    /// Hold the next message without answering, until `releaseHeld()`.
    private var holdNext = false
    private var heldHTTP: [CheckedContinuation<Void, Never>] = []
    public private(set) var heldCount = 0

    public init(session: RecordedSession) {
        self.session = session
    }

    public var openCount: Int { traffic.filter { if case .open = $0 { true } else { false } }.count }

    // MARK: Controls for the checks

    /// The next frame or HTTP request gets no answer until `releaseHeld()`.
    public func holdNextMessage() { holdNext = true }

    public func releaseHeld() {
        holdNext = false
        let waiting = heldHTTP
        heldHTTP.removeAll()
        for continuation in waiting { continuation.resume() }
    }

    /// Drops every open socket, as if the network went away.
    public func dropSockets() async {
        let open = connections
        for connection in open { await connection.drop() }
    }

    public func failOpens(_ count: Int) { failNextOpens = count }

    /// Whether every open socket's client has taken all it was sent and waits for more.
    func isReadToTheEnd() async -> Bool {
        for connection in connections where await !connection.isReadToTheEnd { return false }
        return true
    }

    // MARK: Transport

    public func connect(_ request: TransportRequest) async throws -> any TransportConnection {
        traffic.append(.open(request))
        if failNextOpens > 0 {
            failNextOpens -= 1
            throw PrinterError.transport("connection refused (replay)")
        }
        let connection = ReplayConnection(server: self)
        connections.append(connection)
        return connection
    }

    /// Records a client frame; returns the frames to send back.
    func receive(_ text: String) -> [String] {
        traffic.append(.frame(text))
        if holdNext {
            holdNext = false
            heldCount += 1
            return []
        }
        guard let message = try? JSONValue(parsing: Data(text.utf8)) else { return [] }
        var replies: [JSONValue] = []
        if let method = message["method"]?.stringValue, let id = message["id"] {
            let reply = session.rpc[method] ?? ["result": "ok"]
            if reply["silent"]?.boolValue != true {
                if let error = reply["error"] {
                    replies.append(["jsonrpc": "2.0", "error": error, "id": id])
                } else {
                    replies.append(["jsonrpc": "2.0", "result": reply["result"] ?? "ok", "id": id])
                }
            }
        }
        for rule in session.pushRules where JSONMatch.matches(rule.when, message) {
            replies.append(contentsOf: rule.push)
        }
        return replies.compactMap { try? String(decoding: $0.encoded(), as: UTF8.self) }
    }

    // MARK: HTTPClient

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        traffic.append(.http(request))
        if holdNext {
            holdNext = false
            heldCount += 1
            await withCheckedContinuation { heldHTTP.append($0) }
        }
        guard let route = route(for: request) else {
            unmatchedHTTP.append(request)
            return HTTPResponse(status: 404, body: Data(#"{"error":"No recorded route"}"#.utf8))
        }
        let body = try route.body.map { try $0.encoded() } ?? Data()
        return HTTPResponse(status: route.status, headers: route.headers, body: body)
    }

    private func route(for request: HTTPRequest) -> RecordedSession.Route? {
        let components = URLComponents(url: request.url, resolvingAgainstBaseURL: false)
        let path = components?.percentEncodedPath ?? request.url.path
        let query = components?.percentEncodedQuery
        return session.routes.first { route in
            guard route.method == request.method.uppercased() else { return false }
            var routePath = route.path
            var routeQuery: String?
            if let mark = routePath.firstIndex(of: "?") {
                routeQuery = String(routePath[routePath.index(after: mark)...])
                routePath = String(routePath[..<mark])
            }
            if let routeQuery, routeQuery != query { return false }
            if routePath.hasSuffix("*") { return path.hasPrefix(String(routePath.dropLast())) }
            return path == routePath
        }
    }
}

/// One replayed socket.
actor ReplayConnection: TransportConnection {
    private let server: ReplayServer
    private var inbox: [String] = []
    private var waiter: CheckedContinuation<String, any Error>?
    private var isClosed = false
    /// Client frames whose answers aren't delivered yet.
    private var unanswered = 0

    var isReadToTheEnd: Bool { isClosed || (unanswered == 0 && inbox.isEmpty && waiter != nil) }

    init(server: ReplayServer) {
        self.server = server
    }

    func send(_ text: String) async throws {
        guard !isClosed else { throw PrinterError.transport("closed") }
        unanswered += 1
        defer { unanswered -= 1 }
        for reply in await server.receive(text) { deliver(reply) }
    }

    func receive() async throws -> String {
        if !inbox.isEmpty { return inbox.removeFirst() }
        if isClosed { throw PrinterError.transport("closed") }
        return try await withCheckedThrowingContinuation { waiter = $0 }
    }

    func deliver(_ text: String) {
        guard !isClosed else { return }
        if let waiter {
            self.waiter = nil
            waiter.resume(returning: text)
        } else {
            inbox.append(text)
        }
    }

    func drop() {
        guard !isClosed else { return }
        isClosed = true
        waiter?.resume(throwing: PrinterError.transport("dropped"))
        waiter = nil
    }

    func close() async { drop() }
}
