// SPDX-License-Identifier: MPL-2.0
import Foundation
@testable import PrinterKit

/// Loads a JSON fixture (written from the shapes in Moonraker's API docs).
func fixture(_ name: String) throws -> JSONValue {
    guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
        throw FixtureError.missing(name)
    }
    return try JSONValue(parsing: Data(contentsOf: url))
}

enum FixtureError: Error { case missing(String) }

/// A scripted Moonraker: answers JSON-RPC requests per method, records what was
/// sent, and can push notifications or drop connections. Nothing leaves the process.
actor MockMoonraker {
    enum Reply: Sendable {
        case result(JSONValue)
        case error(code: Int, message: String)
        /// Never answer (for timeouts).
        case silence
    }

    private var replies: [String: Reply] = [:]
    private(set) var requests: [TransportRequest] = []
    private(set) var sent: [JSONValue] = []
    private(set) var connections: [MockConnection] = []
    /// Fail this many upcoming connection attempts.
    var failNextConnects = 0

    init() throws {
        replies = [
            "server.connection.identify": .result(try fixture("identify")),
            "server.info": .result(try fixture("server_info")),
            "printer.objects.subscribe": .result(try fixture("subscribe_snapshot")),
            "printer.info": .result(try fixture("printer_info")),
            "printer.objects.list": .result(["objects": ["webhooks", "print_stats", "extruder", "heater_bed", "fan", "gcode_macro PRINT_START", "gcode_macro _HIDDEN"]]),
        ]
    }

    func setReply(_ method: String, _ reply: Reply) { replies[method] = reply }
    func setFailNextConnects(_ count: Int) { failNextConnects = count }

    var sentMethods: [String] { sent.compactMap { $0["method"]?.stringValue } }
    func sent(_ method: String) -> [JSONValue] { sent.filter { $0["method"]?.stringValue == method } }
    var connectCount: Int { requests.count }
    var current: MockConnection? { connections.last }

    func open(_ request: TransportRequest) throws -> MockConnection {
        requests.append(request)
        if failNextConnects > 0 {
            failNextConnects -= 1
            throw PrinterError.transport("connection refused (mock)")
        }
        let connection = MockConnection(server: self)
        connections.append(connection)
        return connection
    }

    /// Records a request and returns the reply frame to send back, if any.
    func receive(_ text: String) -> String? {
        guard let message = try? JSONValue(parsing: Data(text.utf8)) else { return nil }
        sent.append(message)
        guard let method = message["method"]?.stringValue, let id = message["id"] else { return nil }
        let reply = replies[method] ?? .result("ok")
        let frame: JSONValue
        switch reply {
        case .result(let result): frame = ["jsonrpc": "2.0", "result": result, "id": id]
        case .error(let code, let text): frame = ["jsonrpc": "2.0", "error": ["code": .number(Double(code)), "message": .string(text)], "id": id]
        case .silence: return nil
        }
        return String(decoding: try! frame.encoded(), as: UTF8.self)
    }

    /// Pushes a notification on the current connection.
    func push(_ notification: JSONValue) async {
        await current?.deliver(String(decoding: try! notification.encoded(), as: UTF8.self))
    }

    /// Drops the current connection as if the network went away.
    func dropCurrent() async {
        await current?.drop()
    }
}

struct MockTransport: Transport {
    let server: MockMoonraker

    func connect(_ request: TransportRequest) async throws -> any TransportConnection {
        try await server.open(request)
    }
}

actor MockConnection: TransportConnection {
    private let server: MockMoonraker
    private var inbox: [String] = []
    private var waiter: CheckedContinuation<String, any Error>?
    private(set) var isClosed = false

    init(server: MockMoonraker) {
        self.server = server
    }

    func send(_ text: String) async throws {
        guard !isClosed else { throw PrinterError.transport("closed") }
        if let reply = await server.receive(text) {
            deliver(reply)
        }
    }

    func receive() async throws -> String {
        if !inbox.isEmpty { return inbox.removeFirst() }
        if isClosed { throw PrinterError.transport("closed") }
        return try await withCheckedThrowingContinuation { continuation in
            waiter = continuation
        }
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

/// Records HTTP requests and answers with a canned response.
actor MockHTTPClient: HTTPClient {
    private(set) var requests: [HTTPRequest] = []
    var response: HTTPResponse

    init(response: HTTPResponse) {
        self.response = response
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        return response
    }
}

/// Polls `condition` until it's true or `timeout` passes.
func eventually(
    timeout: Duration = .seconds(2),
    _ condition: @Sendable () async -> Bool
) async -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while clock.now < deadline {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return await condition()
}

/// A Moonraker connection wired to the mocks, with short timeouts and backoff.
func makeHost(
    server: MockMoonraker,
    http: any HTTPClient = MockHTTPClient(response: HTTPResponse(status: 201)),
    apiKey: String? = "test-api-key",
    requestTimeout: Duration = .seconds(2),
    reconnect: ReconnectPolicy = ReconnectPolicy(initialDelay: .milliseconds(10), maximumDelay: .milliseconds(50))
) throws -> MoonrakerConnection {
    MoonrakerConnection(
        configuration: .init(
            endpoint: try PrinterEndpoint("http://printer.local:7125"),
            apiKey: apiKey,
            client: ClientInfo(name: "Forge", version: "0.0.1", kind: .mobile, url: "https://example.invalid/forge"),
            requestTimeout: requestTimeout,
            reconnect: reconnect
        ),
        transport: MockTransport(server: server),
        http: http
    )
}

/// A host serving one file the way Moonraker does: `Range: bytes=-N` and `bytes=a-b` get a
/// `206` with `Content-Range`, no range gets the whole file. Counts the bytes it sent.
actor RangeServingHTTPClient: HTTPClient {
    let file: Data
    private(set) var requests: [HTTPRequest] = []
    private(set) var bytesSent = 0

    init(file: Data) { self.file = file }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        guard let range = request.headers["Range"], range.hasPrefix("bytes=") else {
            bytesSent += file.count
            return HTTPResponse(status: 200, body: file)
        }
        let spec = range.dropFirst("bytes=".count)
        let parts = spec.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        let lower: Int, upper: Int   // inclusive
        if parts.count == 2, parts[0] == nil, let suffix = parts[1] {
            lower = max(0, file.count - suffix)
            upper = file.count - 1
        } else if parts.count == 2, let a = parts[0] {
            lower = a
            upper = min(file.count - 1, parts[1] ?? file.count - 1)
        } else {
            return HTTPResponse(status: 416)
        }
        guard lower <= upper else { return HTTPResponse(status: 416) }
        let body = file.subdata(in: lower..<(upper + 1))
        bytesSent += body.count
        return HTTPResponse(status: 206, headers: ["content-range": "bytes \(lower)-\(upper)/\(file.count)"], body: body)
    }
}
