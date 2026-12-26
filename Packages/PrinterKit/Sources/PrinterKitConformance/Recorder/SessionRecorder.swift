// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// Records a connector's session with a real host as a `RecordedSession` file. It sits
/// between the connector and the network, as both its `Transport` and its `HTTPClient`:
///
/// ```swift
/// let recorder = try SessionRecorder(connector: .octoPrint, endpoint: endpoint)
/// let connection = OctoPrintConnection(configuration: …, transport: recorder, http: recorder)
/// try await connection.connect()
/// let json = try await recorder.session(from: connection, watching: .seconds(5), source: "OctoPrint 2.0.3, 2026-12-26", description: "Idle.")
/// ```
///
/// By default it lets only reads through, so recording a printer can't move it, heat it
/// or touch its files. The recording holds no keys, names, addresses or paths: each reply
/// is cut down to the fields `RecordingRules` allows, with neutral names (`NeutralNames`).
/// The replies as they came stay in memory and are never written.
public actor SessionRecorder: Transport, HTTPClient {
    public enum Access: Sendable {
        /// Anything that isn't a read throws before it reaches the host.
        case reads
        /// Commands go through too: only for a host with a virtual printer.
        case readsAndCommands
    }

    private enum Exchange {
        case sent(JSONValue)
        case received(JSONValue)
        case http(HTTPRequest, RecordingRules.Route, path: String, HTTPResponse)
    }

    private let connector: ConnectorID
    private let endpoint: PrinterEndpoint
    private let access: Access
    private let rules: RecordingRules
    private let transport: any Transport
    private let http: any HTTPClient
    private var exchanges: [Exchange] = []
    private var socketsOpened = 0
    /// Off once the snapshot is taken: what the host pushes later isn't in it.
    private var recordsPushes = true

    /// Throws for a connector without recording rules.
    public init(
        connector: ConnectorID,
        endpoint: PrinterEndpoint,
        allowing access: Access = .reads,
        transport: any Transport = URLSessionWebSocketTransport(),
        http: any HTTPClient = URLSessionHTTPClient()
    ) throws {
        rules = try RecordingRules.rules(for: connector)
        self.connector = connector
        self.endpoint = endpoint
        self.access = access
        self.transport = transport
        self.http = http
    }

    // MARK: - Recording

    /// Watches the connected `connection` for `duration`, reads its files, cameras and
    /// history, and returns the session. `expect` is what the connection reported.
    ///
    /// `commands` runs last, on a recorder that allows them; the host's answers are
    /// recorded, refusals included.
    public func session(
        from connection: any PrinterConnection,
        watching duration: Duration,
        source: String,
        description: String,
        commands: (@Sendable (any PrinterConnection) async throws -> Void)? = nil
    ) async throws -> JSONValue {
        try await Task.sleep(for: duration)
        recordsPushes = false
        try await waitUntilSettled(connection)
        let snapshot = await connection.currentSnapshot
        let identity = await connection.identity
        let capabilities = await connection.capabilities

        if capabilities.contains(.fileUploading), let files = connection as? any FileUploading {
            try await read { _ = try await files.files() }
        }
        if capabilities.contains(.webcams), let cameras = connection as? any Webcams {
            try await read { _ = try await cameras.webcams() }
        }
        if capabilities.contains(.jobHistory), let jobs = connection as? any JobHistory {
            try await read { _ = try await jobs.history(limit: 20) }
        }
        try await commands?(connection)
        guard socketsOpened == 1, await connection.connectionState == .connected else { throw PrinterError.connectionClosed }

        var names = NeutralNames()
        let routes = try httpRoutes(&names)
        let socket = try rules.calls.isEmpty ? authenticatedSocket(&names) : jsonRPCSocket(&names)
        var expect = try expectation(snapshot, identity, capabilities, notAdopted: Set(PrinterCapability.allCases).subtracting(PrinterCapability.adopted(by: connection)), &names)
        if let path = uploadedPath(in: routes) { expect["upload"] = ["path": .string(path)] }
        let refused = refusedJobCommands()
        if !refused.isEmpty { expect["refuses"] = .array(refused.map(JSONValue.string)) }
        return [
            "connector": .string(connector.rawValue), "source": .string(source), "description": .string(description),
            "socket": socket, "http": .array(routes), "expect": .object(expect),
        ]
    }

    /// The session as it's kept in a file: readable, and the same for the same session.
    public static func fileData(_ session: JSONValue) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(session) + Data("\n".utf8)
    }

    /// A host may refuse a read or answer it oddly; that answer is part of the recording.
    /// Losing the host isn't.
    private func read(_ body: () async throws -> Void) async throws {
        do {
            try await body()
        } catch let error as PrinterError {
            switch error {
            case .rpc, .http, .unauthorized, .notAllowed, .decoding: return
            default: throw error
            }
        }
    }

    /// Waits until the connector has made what it will of the last push: nothing sent,
    /// nothing received and nothing new reported for a moment.
    private func waitUntilSettled(_ connection: any PrinterConnection) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(10)
        var quietSince = clock.now
        var last = (exchanges.count, await connection.currentSnapshot, await connection.identity)
        while clock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
            let now = (exchanges.count, await connection.currentSnapshot, await connection.identity)
            if now != last {
                last = now
                quietSince = clock.now
            } else if clock.now - quietSince >= .milliseconds(200) {
                return
            }
        }
        throw PrinterError.timeout(method: "recording: the connection didn't settle")
    }

    // MARK: - Transport

    public func connect(_ request: TransportRequest) async throws -> any TransportConnection {
        socketsOpened += 1
        return RecordedConnection(link: try await transport.connect(request), recorder: self)
    }

    fileprivate func willSend(_ text: String) throws {
        let message = try JSONValue(parsing: Data(text.utf8))
        if let method = message["method"]?.stringValue {
            guard rules.calls[method] != nil else { throw PrinterError.unsupported("The recorder only reads: it doesn't send \(method)") }
        } else {
            guard let keys = message.objectValue?.keys, keys.allSatisfy(rules.frames.contains) else {
                throw PrinterError.unsupported("The recorder has no rule for this socket message")
            }
        }
        exchanges.append(.sent(message))
    }

    /// Whether the connector gets to see this frame.
    fileprivate func didReceive(_ text: String) -> Bool {
        let messages = OctoPrintConnection.messages(in: text)
        guard recordsPushes || messages.contains(where: Self.isReply) else { return false }
        exchanges += messages.map(Exchange.received)
        return true
    }

    private static func isReply(_ message: JSONValue) -> Bool {
        message["method"] == nil && message["id"]?.intValue != nil
    }

    // MARK: - HTTPClient

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let (route, path) = try route(for: request)
        let response = try await http.send(request)
        exchanges.append(.http(request, route, path: path, response))
        return response
    }

    /// The rule for a request, and its path below the host's address.
    private func route(for request: HTTPRequest) throws -> (RecordingRules.Route, path: String) {
        let base = URLComponents(url: endpoint.baseURL, resolvingAgainstBaseURL: false)?.percentEncodedPath ?? ""
        let components = URLComponents(url: request.url, resolvingAgainstBaseURL: false)
        guard let full = components?.percentEncodedPath, full.hasPrefix(base) else {
            throw PrinterError.unsupported("The recorder only talks to the printer's own address")
        }
        let path = String(full.dropFirst(base.count)), query = components?.percentEncodedQuery
        guard let route = rules.routes.first(where: { route in
            guard route.method == request.method.uppercased(), route.query == query else { return false }
            return route.path.hasSuffix("*") ? path.hasPrefix(route.path.dropLast()) : path == route.path
        }) else { throw PrinterError.unsupported("The recorder has no rule for this \(request.method) request") }

        let isRead = try route.isRead && (route.body == nil || route.body == JSONValue(parsing: request.body))
        guard isRead || (access == .readsAndCommands && !route.isRead) else {
            throw PrinterError.unsupported("The recorder only reads: it doesn't send \(route.method) \(route.path)")
        }
        return (route, path)
    }

    // MARK: - Writing the session

    private func httpRoutes(_ names: inout NeutralNames) throws -> [JSONValue] {
        var result: [JSONValue] = []
        for case .http(_, let route, let path, let response) in exchanges {
            var recordedPath = path
            if route.path.hasSuffix("*") {
                let prefix = route.path.dropLast()
                let file = String(path.dropFirst(prefix.count))
                recordedPath = prefix + names.filePath(file.removingPercentEncoding ?? file)
            }
            if let query = route.query { recordedPath += "?" + query }
            var entry: [String: JSONValue] = ["method": .string(route.method), "path": .string(recordedPath), "status": .number(Double(response.status))]
            let rule = (200..<300).contains(response.status) ? route.reply : rules.error
            if let rule, let body = try? JSONValue(parsing: response.body) { entry["body"] = rule.apply(to: body, &names) }

            // A session has one answer per request, so two different ones can't both be right.
            if let earlier = result.first(where: { $0["method"] == entry["method"] && $0["path"] == entry["path"] }) {
                guard earlier == .object(entry) else {
                    throw PrinterError.decoding("The host's answer to \(route.method) \(route.path) changed while recording. Record again.")
                }
            } else {
                result.append(.object(entry))
            }
        }
        return result
    }

    /// OctoPrint's push socket: everything it sends follows the client's `auth`.
    private func authenticatedSocket(_ names: inout NeutralNames) throws -> JSONValue {
        var sent: String?
        var pushes: [JSONValue] = []
        for exchange in exchanges {
            switch exchange {
            case .sent(let message): sent = sent ?? message["auth"]?.stringValue
            case .received(let message): if let kept = keptPush(message, &names) { pushes.append(kept) }
            case .http: continue
            }
        }
        // The replay matches on `auth`: the login's user and session, joined.
        for case .http(_, let route, _, let response) in exchanges where route.path == "/api/login" {
            guard let login = try? JSONValue(parsing: response.body), let user = login["name"]?.stringValue,
                  let session = login["session"]?.stringValue, "\(user):\(session)" == sent else { continue }
            let auth = "\(names.name(.user, for: user)):\(names.name(.session, for: session))"
            return ["on": [["when": ["auth": .string(auth)], "push": .array(pushes)]]]
        }
        throw PrinterError.decoding("The socket wasn't authenticated with the recorded login")
    }

    /// What a recording keeps of a push; nil when that's nothing.
    private func keptPush(_ message: JSONValue, _ names: inout NeutralNames) -> JSONValue? {
        guard let kept = rules.push(message)?.apply(to: message, &names), kept.objectValue?.isEmpty == false else { return nil }
        return kept
    }

    /// Moonraker's socket: answers by method, and pushes after the last call that had been
    /// answered when they came, which is the order a replay gives them back in.
    private func jsonRPCSocket(_ names: inout NeutralNames) throws -> JSONValue {
        var methods: [Int: String] = [:]
        var answers: [String: JSONValue] = [:]
        var lastAnswered: String?
        var pushes: [(method: String, messages: [JSONValue])] = []
        for exchange in exchanges {
            switch exchange {
            case .http: continue
            case .sent(let message):
                if let id = message["id"]?.intValue { methods[id] = message["method"]?.stringValue }
            case .received(let message) where Self.isReply(message):
                guard let id = message["id"]?.intValue, let method = methods[id], let rule = rules.calls[method] else { continue }
                lastAnswered = method
                let answer: JSONValue
                if let error = message["error"] {
                    answer = ["error": FieldRule.object(["code": .number, "message": .message]).apply(to: error, &names) ?? [:]]
                } else if let result = rule.apply(to: message["result"] ?? .null, &names) {
                    answer = ["result": result]
                } else {
                    continue  // Not the documented shape; a replay answers `"ok"`.
                }
                guard answers[method] == nil || answers[method] == answer else {
                    throw PrinterError.decoding("The host's answer to \(method) changed while recording. Record again.")
                }
                answers[method] = answer
            case .received(let message):
                guard let kept = keptPush(message, &names) else { continue }
                let method = lastAnswered ?? "server.connection.identify"
                if pushes.last?.method == method { pushes[pushes.count - 1].messages.append(kept) } else { pushes.append((method, [kept])) }
            }
        }
        return [
            "rpc": .object(answers),
            "on": .array(pushes.map { ["when": ["method": .string($0.method)], "push": .array($0.messages)] }),
        ]
    }

    private func expectation(
        _ snapshot: PrinterSnapshot, _ identity: PrinterIdentity, _ capabilities: Set<PrinterCapability>,
        notAdopted: Set<PrinterCapability>, _ names: inout NeutralNames
    ) throws -> [String: JSONValue] {
        var who: [String: JSONValue] = ["connector": .string(identity.connector.rawValue)]
        who["host"] = identity.host.map { .string(NeutralNames.softwareName($0)) }
        who["firmware"] = identity.firmware.map { .string(NeutralNames.softwareName($0)) }
        who["printerModel"] = identity.printerModel.map { .string(names.name(.printer, for: $0)) }
        who["hostname"] = identity.hostname.map { .string(names.name(.host, for: $0)) }

        var state: [String: JSONValue] = ["firmware": .string(PrinterConformance.name(of: snapshot.firmware)), "job": .null]
        state["progress"] = snapshot.progress.map(JSONValue.number)
        if let job = snapshot.job {
            let word = PrinterConformance.name(of: job.state)
            guard ["idle", "printing", "paused", "complete", "cancelled", "error", "cancelling"].contains(word) else {
                throw PrinterError.decoding("The connector reported a job state the recorder doesn't know")
            }
            var kept: [String: JSONValue] = ["state": .string(word)]
            kept["file"] = job.file.map { .string(names.filePath($0)) }
            kept["layer"] = job.layer.map { .number(Double($0)) }
            kept["layerCount"] = job.layerCount.map { .number(Double($0)) }
            kept["timeLeft"] = job.timeLeft.map(JSONValue.number)
            state["job"] = .object(kept)
        }
        let heaters = snapshot.heaters.compactMap { heater -> [String: JSONValue]? in
            guard let id = OctoPrintConnection.heaterRole(heater.id) != nil ? heater.id : names.klipperObject(heater.id) else { return nil }
            var role = PrinterConformance.name(of: heater.role)
            if case .other = heater.role { role = PrinterConformance.name(of: HeaterRole.other(KlipperObjects.shortName(id))) }
            var kept: [String: JSONValue] = ["id": .string(id), "role": .string(role)]
            kept["actual"] = heater.actual.map(JSONValue.number)
            kept["target"] = heater.target.map(JSONValue.number)
            return kept
        }
        state["heaters"] = .array(heaters.map(JSONValue.object))
        state["heaterOrder"] = .array(heaters.compactMap { $0["id"] })

        func list(_ capabilities: Set<PrinterCapability>) -> JSONValue { .array(capabilities.map(\.rawValue).sorted().map(JSONValue.string)) }
        return ["identity": .object(who), "capabilities": list(capabilities), "notAdopted": list(notAdopted), "snapshot": .object(state)]
    }

    private func uploadedPath(in routes: [JSONValue]) -> String? {
        let body = routes.first { $0["method"] == "POST" && $0["path"] == "/api/files/local" }?["body"]
        return (body?["files"]?["local"] ?? body?["file"])?["path"]?.stringValue
    }

    /// The job commands the host answered with 409, as `expect.refuses` names them.
    private func refusedJobCommands() -> [String] {
        var refused: [String] = []
        for case .http(let request, let route, _, let response) in exchanges where route.path == "/api/job" && response.status == 409 {
            let body = try? JSONValue(parsing: request.body)
            if let name = (body?["action"] ?? body?["command"])?.stringValue, !refused.contains(name) { refused.append(name) }
        }
        return refused
    }
}

/// A socket whose traffic goes past the recorder.
private struct RecordedConnection: TransportConnection {
    let link: any TransportConnection
    let recorder: SessionRecorder

    func send(_ text: String) async throws {
        try await recorder.willSend(text)
        try await link.send(text)
    }

    func receive() async throws -> String {
        while true {
            let text = try await link.receive()
            if await recorder.didReceive(text) { return text }
        }
    }

    func close() async { await link.close() }
}
