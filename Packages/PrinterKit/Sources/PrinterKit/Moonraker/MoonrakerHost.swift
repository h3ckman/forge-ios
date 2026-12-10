// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A Klipper printer through Moonraker's JSON-RPC WebSocket API (D-04), written
/// from Moonraker's published API documentation.
///
/// On `connect()` it opens `/websocket`, identifies (`server.connection.identify`,
/// with the API key if one is set), reads `server.info`, and, once Klippy is
/// ready, subscribes to the objects in `Configuration.subscribedObjects`. Status
/// diffs from `notify_status_update` are merged into one `PrinterState`. If the
/// socket drops it reconnects with backoff, then identifies and resubscribes.
public actor MoonrakerHost: PrinterHost {
    public struct Configuration: Sendable {
        public var endpoint: MoonrakerEndpoint
        /// Moonraker API key (`X-Api-Key`), if the host requires one.
        public var apiKey: String?
        public var client: ClientInfo
        public var requestTimeout: Duration
        /// Uploads can take a while on a slow link.
        public var uploadTimeout: Duration
        public var reconnect: ReconnectPolicy
        /// Objects to subscribe to; `nil` means every field of that object.
        public var subscribedObjects: [String: [String]?]

        public static let defaultObjects: [String: [String]?] = [
            "webhooks": nil,
            "print_stats": nil,
            "virtual_sdcard": nil,
            "display_status": nil,
            "toolhead": nil,
            "extruder": nil,
            "heater_bed": nil,
            "fan": nil,
            "gcode_move": nil,
        ]

        public init(
            endpoint: MoonrakerEndpoint,
            apiKey: String? = nil,
            client: ClientInfo = ClientInfo(name: "PrinterKit", version: PrinterKitInfo.version, url: PrinterKitInfo.url),
            requestTimeout: Duration = .seconds(10),
            uploadTimeout: Duration = .seconds(600),
            reconnect: ReconnectPolicy = ReconnectPolicy(),
            subscribedObjects: [String: [String]?] = Configuration.defaultObjects
        ) {
            self.endpoint = endpoint
            self.apiKey = apiKey
            self.client = client
            self.requestTimeout = requestTimeout
            self.uploadTimeout = uploadTimeout
            self.reconnect = reconnect
            self.subscribedObjects = subscribedObjects
        }
    }

    public nonisolated let configuration: Configuration
    private let transport: any Transport
    private let http: any HTTPClient

    private var connection: JSONRPCConnection?
    private var monitorTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var wantsConnection = false

    public private(set) var connectionState: ConnectionState = .disconnected
    public private(set) var currentState = PrinterState()
    /// The id Moonraker gave this socket at identify.
    public private(set) var connectionID: Int?

    private var stateObservers: [UUID: AsyncStream<PrinterState>.Continuation] = [:]
    private var eventObservers: [UUID: AsyncStream<PrinterEvent>.Continuation] = [:]

    public init(
        configuration: Configuration,
        transport: any Transport = URLSessionWebSocketTransport(),
        http: any HTTPClient = URLSessionHTTPClient()
    ) {
        self.configuration = configuration
        self.transport = transport
        self.http = http
    }

    // MARK: - Connection

    public func connect() async throws {
        guard connection == nil, reconnectTask == nil else { return }
        wantsConnection = true
        setConnectionState(.connecting)
        do {
            try await establish()
        } catch {
            wantsConnection = false
            setConnectionState(.disconnected)
            throw JSONRPCConnection.asPrinterError(error)
        }
    }

    public func disconnect() async {
        wantsConnection = false
        reconnectTask?.cancel()
        reconnectTask = nil
        monitorTask?.cancel()
        monitorTask = nil
        let open = connection
        connection = nil
        connectionID = nil
        await open?.close()
        setConnectionState(.disconnected)
    }

    /// Opens a socket, identifies, and subscribes. Used by connect and reconnect.
    private func establish() async throws {
        let request = TransportRequest(url: configuration.endpoint.webSocketURL, headers: authHeaders)
        let link = try await transport.connect(request)
        let rpc = JSONRPCConnection(link: link)
        await rpc.start()

        do {
            var identify: [String: JSONValue] = [
                "client_name": .string(configuration.client.name),
                "version": .string(configuration.client.version),
                "type": .string(configuration.client.kind.rawValue),
                "url": .string(configuration.client.url),
            ]
            if let apiKey = configuration.apiKey { identify["api_key"] = .string(apiKey) }
            let identity = try await rpc.call("server.connection.identify", params: .object(identify), timeout: configuration.requestTimeout)

            guard wantsConnection else {
                await rpc.close()
                throw PrinterError.cancelled
            }
            connection = rpc
            connectionID = identity["connection_id"]?.intValue

            // Klippy may be down (startup, error); then subscribe on notify_klippy_ready.
            let info = ServerInfo(try await rpc.call("server.info", timeout: configuration.requestTimeout))
            if let state = info.klippyState {
                apply(["webhooks": ["state": .string(state.rawValue)]], eventTime: nil)
            }
            if info.klippyState == .ready {
                try? await subscribe(on: rpc)
            }
            // disconnect() may have run while this was awaiting.
            guard wantsConnection, connection === rpc else { throw PrinterError.cancelled }
        } catch {
            if connection === rpc { connection = nil }
            await rpc.close()
            throw error
        }

        setConnectionState(.connected(connectionID: connectionID))
        monitorTask = Task { [weak self] in
            for await notification in rpc.notifications {
                await self?.handle(notification)
            }
            await self?.connectionEnded(rpc)
        }
    }

    private func subscribe(on rpc: JSONRPCConnection) async throws {
        let objects = JSONValue.object(configuration.subscribedObjects.mapValues { fields in
            fields.map { .array($0.map(JSONValue.string)) } ?? .null
        })
        let result = try await rpc.call("printer.objects.subscribe", params: ["objects": objects], timeout: configuration.requestTimeout)
        // The reply is a full snapshot of the subscribed objects: it replaces them.
        var raw = currentState.raw
        for (name, value) in result["status"]?.objectValue ?? [:] { raw[name] = value }
        currentState = PrinterState(raw: raw, eventTime: result["eventtime"]?.doubleValue ?? currentState.eventTime)
        publishState()
    }

    private func connectionEnded(_ rpc: JSONRPCConnection) {
        guard connection === rpc else { return }
        connection = nil
        connectionID = nil
        monitorTask = nil
        guard wantsConnection else {
            setConnectionState(.disconnected)
            return
        }
        startReconnecting()
    }

    private func startReconnecting() {
        guard reconnectTask == nil else { return }
        reconnectTask = Task { [weak self] in
            await self?.reconnectLoop()
        }
    }

    private func reconnectLoop() async {
        var attempt = 0
        while wantsConnection, !Task.isCancelled {
            attempt += 1
            if let limit = configuration.reconnect.maximumAttempts, attempt > limit {
                wantsConnection = false
                reconnectTask = nil
                setConnectionState(.failed(.connectionClosed))
                return
            }
            let delay = configuration.reconnect.delay(forAttempt: attempt)
            setConnectionState(.reconnecting(attempt: attempt, delay: delay))
            do {
                try await Task.sleep(for: delay)
            } catch {
                return  // cancelled by disconnect()
            }
            guard wantsConnection else { return }
            do {
                try await establish()
                reconnectTask = nil
                return
            } catch {
                continue
            }
        }
    }

    // MARK: - Notifications

    private func handle(_ notification: JSONRPCNotification) async {
        switch notification.method {
        case "notify_status_update":
            // params: [ {object: {changed fields}}, eventtime ]
            guard let diff = notification.params?[0]?.objectValue else { return }
            apply(diff, eventTime: notification.params?[1]?.doubleValue)
        case "notify_klippy_ready":
            apply(["webhooks": ["state": "ready"]], eventTime: nil)
            if let rpc = connection { try? await subscribe(on: rpc) }
            publish(.klippyReady)
        case "notify_klippy_shutdown":
            apply(["webhooks": ["state": "shutdown"]], eventTime: nil)
            publish(.klippyShutdown)
        case "notify_klippy_disconnected":
            apply(["webhooks": ["state": "disconnected"]], eventTime: nil)
            publish(.klippyDisconnected)
        case "notify_gcode_response":
            if let line = notification.params?[0]?.stringValue { publish(.gcodeResponse(line)) }
        case "notify_filelist_changed":
            let change = notification.params?[0]
            publish(.fileListChanged(
                action: change?["action"]?.stringValue ?? "",
                item: change?["item"].flatMap(RemoteFile.init)
            ))
        default:
            publish(.notification(notification))
        }
    }

    private func apply(_ diff: [String: JSONValue], eventTime: Double?) {
        currentState = currentState.merging(diff, eventTime: eventTime)
        publishState()
    }

    // MARK: - Streams

    public func states() -> AsyncStream<PrinterState> {
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterState.self, bufferingPolicy: .bufferingNewest(64))
        let id = UUID()
        stateObservers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeStateObserver(id) }
        }
        continuation.yield(currentState)
        return stream
    }

    public func events() -> AsyncStream<PrinterEvent> {
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterEvent.self, bufferingPolicy: .bufferingNewest(256))
        let id = UUID()
        eventObservers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeEventObserver(id) }
        }
        return stream
    }

    private func removeStateObserver(_ id: UUID) { stateObservers[id] = nil }
    private func removeEventObserver(_ id: UUID) { eventObservers[id] = nil }

    private func publishState() {
        for observer in stateObservers.values { observer.yield(currentState) }
    }

    private func publish(_ event: PrinterEvent) {
        for observer in eventObservers.values { observer.yield(event) }
    }

    private func setConnectionState(_ state: ConnectionState) {
        guard state != connectionState else { return }
        connectionState = state
        publish(.connection(state))
    }

    // MARK: - Requests

    /// Calls any Moonraker JSON-RPC method on the live connection.
    public func call(_ method: String, params: JSONValue? = nil) async throws -> JSONValue {
        guard let connection else { throw PrinterError.notConnected }
        return try await connection.call(method, params: params, timeout: configuration.requestTimeout)
    }

    private func callExpectingOK(_ method: String, params: JSONValue? = nil) async throws {
        _ = try await call(method, params: params)
    }

    public func serverInfo() async throws -> ServerInfo {
        ServerInfo(try await call("server.info"))
    }

    public func printerInfo() async throws -> PrinterInfo {
        PrinterInfo(try await call("printer.info"))
    }

    public func objectNames() async throws -> [String] {
        try await call("printer.objects.list")["objects"]?.arrayValue?.compactMap(\.stringValue) ?? []
    }

    public func queryObjects(_ objects: [String: [String]?]) async throws -> [String: JSONValue] {
        let params = JSONValue.object(objects.mapValues { fields in
            fields.map { .array($0.map(JSONValue.string)) } ?? .null
        })
        return try await call("printer.objects.query", params: ["objects": params])["status"]?.objectValue ?? [:]
    }

    public func files(root: String = "gcodes") async throws -> [RemoteFile] {
        let result = try await call("server.files.list", params: ["root": .string(root)])
        guard let entries = result.arrayValue else { throw PrinterError.decoding("server.files.list didn't return a list") }
        return entries.compactMap(RemoteFile.init)
    }

    public func webcams() async throws -> [Webcam] {
        try await call("server.webcams.list")["webcams"]?.arrayValue?.compactMap(Webcam.init) ?? []
    }

    public func startPrint(filename: String) async throws {
        try await callExpectingOK("printer.print.start", params: ["filename": .string(filename)])
    }

    public func pausePrint() async throws { try await callExpectingOK("printer.print.pause") }
    public func resumePrint() async throws { try await callExpectingOK("printer.print.resume") }
    public func cancelPrint() async throws { try await callExpectingOK("printer.print.cancel") }
    public func emergencyStop() async throws { try await callExpectingOK("printer.emergency_stop") }

    public func runGCode(_ script: String) async throws {
        try await callExpectingOK("printer.gcode.script", params: ["script": .string(script)])
    }

    // MARK: - Upload (HTTP)

    /// Uploads a file with `POST /server/files/upload` (multipart), with a SHA-256
    /// checksum where available. With `options.startPrint`, Moonraker starts the
    /// print once the upload lands: run the preflight checklist first (D-17).
    public func upload(_ data: Data, filename: String, options: UploadOptions = UploadOptions()) async throws -> UploadResult {
        let checksum = options.sendChecksum ? Checksum.sha256Hex(data) : nil

        var form = MultipartForm()
        form.addField("root", options.root)
        if let path = options.path { form.addField("path", path) }
        if let checksum { form.addField("checksum", checksum) }
        if options.startPrint { form.addField("print", "true") }
        form.addFile("file", filename: filename, contentType: "application/octet-stream", data: data)

        var headers = authHeaders
        headers["Content-Type"] = form.contentType
        let request = HTTPRequest(
            method: "POST",
            url: configuration.endpoint.httpURL(path: "/server/files/upload"),
            headers: headers,
            body: form.finished()
        )

        let response = try await withTimeout(configuration.uploadTimeout, method: "upload") { [http] in
            try await http.send(request)
        }
        guard (200..<300).contains(response.status) else {
            let message = Self.errorMessage(from: response.body)
            switch response.status {
            case 401, 403: throw PrinterError.unauthorized(message)
            case 422 where checksum != nil: throw PrinterError.checksumMismatch(message)
            default: throw PrinterError.http(status: response.status, message: message)
            }
        }
        let json: JSONValue
        do {
            json = try JSONValue(parsing: response.body)
        } catch {
            throw PrinterError.decoding("Upload reply isn't JSON")
        }
        return try UploadResult(json, checksum: checksum)
    }

    /// Reads a file and uploads it under its own name.
    public func upload(fileAt url: URL, options: UploadOptions = UploadOptions()) async throws -> UploadResult {
        // TODO: stream large files instead of reading them into memory.
        let data = try Data(contentsOf: url)
        return try await upload(data, filename: url.lastPathComponent, options: options)
    }

    // MARK: - Helpers

    private var authHeaders: [String: String] {
        guard let apiKey = configuration.apiKey else { return [:] }
        return ["X-Api-Key": apiKey]
    }

    static func errorMessage(from body: Data) -> String {
        if let json = try? JSONValue(parsing: body), let message = json["error"]?["message"]?.stringValue {
            return message
        }
        return String(decoding: body.prefix(500), as: UTF8.self)
    }

    private func withTimeout<T: Sendable>(
        _ timeout: Duration, method: String, _ operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw PrinterError.timeout(method: method)
            }
            defer { group.cancelAll() }
            guard let result = try await group.next() else { throw PrinterError.cancelled }
            return result
        }
    }
}

/// PrinterKit's own identity, the default `ClientInfo`.
public enum PrinterKitInfo {
    public static let version = "0.1.0"
    public static let url = "https://github.com/h3ckman/forge-ios"
}
