// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A Klipper printer through Moonraker's JSON-RPC WebSocket API, written from
/// Moonraker's published API documentation (see `README.md` beside this file).
/// Reaches stock Klipper printers (Qidi, Sovol, Elegoo Neptune 4…) and any printer
/// with a Klipper Pi (forge D-39).
///
/// On `connect()` it opens `/websocket`, identifies (`server.connection.identify`,
/// with the API key if one is set), reads `server.info`, and, once Klippy is ready,
/// reads `printer.info` and the object list and subscribes to the objects the
/// snapshot needs. Status diffs from `notify_status_update` are merged into one
/// Klipper state, which becomes the neutral `PrinterSnapshot`. If the socket drops
/// it reconnects with backoff, then identifies and resubscribes.
public actor MoonrakerConnection: PrinterConnection, FileUploading, JobControlling, EmergencyStopping,
    TemperatureControlling, MotionControlling, GCodeConsole, MacroRunning, Webcams, ExcludingObjects, JobHistory,
    LogReading
{
    public struct Configuration: Sendable {
        public var endpoint: PrinterEndpoint
        /// Moonraker API key (`X-Api-Key`), if the host requires one.
        public var apiKey: String?
        public var client: ClientInfo
        public var requestTimeout: Duration
        /// Uploads can take a while on a slow link.
        public var uploadTimeout: Duration
        public var reconnect: ReconnectPolicy
        /// Klipper objects always subscribed to (`nil` = every field). Heaters,
        /// fans and `exclude_object` are added when the printer has them.
        public var subscribedObjects: [String: [String]?]

        public static let defaultObjects: [String: [String]?] = KlipperObjects.base

        public init(
            endpoint: PrinterEndpoint,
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
    public private(set) var identity = PrinterIdentity(connector: .moonraker)
    public private(set) var capabilities: Set<PrinterCapability> = MoonrakerConnection.baseCapabilities
    /// The id Moonraker gave this socket at identify.
    public private(set) var connectionID: Int?

    var klipper = KlipperState()
    public private(set) var currentSnapshot = PrinterSnapshot()
    /// Moonraker's loaded components, from `server.info`.
    private var components: [String] = []
    /// Klipper's objects, from `printer.objects.list`.
    private var objectNames: [String] = []

    private let snapshotBroadcast = Broadcast<PrinterSnapshot>(bufferSize: 64)
    private let eventBroadcast = Broadcast<PrinterEvent>(bufferSize: 256)

    /// What any Moonraker host can do; webcams, history and object exclusion depend
    /// on what's loaded.
    static let baseCapabilities: Set<PrinterCapability> = [
        .fileUploading, .jobControlling, .emergencyStopping, .temperatureControlling,
        .motionControlling, .gcodeConsole, .macroRunning, .logReading,
    ]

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
        let request = TransportRequest(url: configuration.endpoint.webSocketURL(path: "/websocket"), headers: authHeaders)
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
            let reply = try await rpc.call("server.connection.identify", params: .object(identify), timeout: configuration.requestTimeout)

            guard wantsConnection else {
                await rpc.close()
                throw PrinterError.cancelled
            }
            connection = rpc
            connectionID = reply["connection_id"]?.intValue

            // Klippy may be down (startup, error); then subscribe on notify_klippy_ready.
            let info = ServerInfo(try await rpc.call("server.info", timeout: configuration.requestTimeout))
            components = info.components
            var newIdentity = identity
            newIdentity.host = info.moonrakerVersion.map { "Moonraker \($0)" }
            setIdentity(newIdentity)
            if let state = info.klippyState {
                apply(["webhooks": ["state": .string(state.rawValue), "state_message": .null]], eventTime: nil)
            }
            updateCapabilities()
            if info.klippyState == .ready {
                await klippyReady(on: rpc)
            }
            // disconnect() may have run while this was awaiting.
            guard wantsConnection, connection === rpc else { throw PrinterError.cancelled }
        } catch {
            if connection === rpc { connection = nil }
            await rpc.close()
            throw error
        }

        setConnectionState(.connected)
        monitorTask = Task { [weak self] in
            for await notification in rpc.notifications {
                await self?.handle(notification)
            }
            await self?.connectionEnded(rpc)
        }
    }

    /// Klippy is ready: learn the firmware and its objects, then subscribe.
    private func klippyReady(on rpc: JSONRPCConnection) async {
        if let reply = try? await rpc.call("printer.info", timeout: configuration.requestTimeout) {
            let info = PrinterInfo(reply)
            var newIdentity = identity
            newIdentity.firmware = info.softwareVersion.map { "Klipper \($0)" }
            newIdentity.hostname = info.hostname
            setIdentity(newIdentity)
        }
        if let reply = try? await rpc.call("printer.objects.list", timeout: configuration.requestTimeout) {
            objectNames = reply["objects"]?.arrayValue?.compactMap(\.stringValue) ?? []
            updateCapabilities()
        }
        try? await subscribe(on: rpc)
    }

    private func subscribe(on rpc: JSONRPCConnection) async throws {
        let wanted = KlipperObjects.subscription(base: configuration.subscribedObjects, available: objectNames)
        let objects = JSONValue.object(wanted.mapValues { fields in
            fields.map { .array($0.map(JSONValue.string)) } ?? .null
        })
        let result = try await rpc.call("printer.objects.subscribe", params: ["objects": objects], timeout: configuration.requestTimeout)
        // The reply is a full snapshot of the subscribed objects: it replaces them.
        var raw = klipper.raw
        for (name, value) in result["status"]?.objectValue ?? [:] { raw[name] = value }
        replaceState(KlipperState(raw: raw, eventTime: result["eventtime"]?.doubleValue ?? klipper.eventTime))
        if let volume = klipper.toolhead.buildVolume {
            var newIdentity = identity
            newIdentity.buildVolume = volume
            setIdentity(newIdentity)
        }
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
            apply(["webhooks": ["state": "ready", "state_message": .null]], eventTime: nil)
            if let rpc = connection { await klippyReady(on: rpc) }
        case "notify_klippy_shutdown":
            apply(["webhooks": ["state": "shutdown", "state_message": .null]], eventTime: nil)
        case "notify_klippy_disconnected":
            apply(["webhooks": ["state": "disconnected", "state_message": .null]], eventTime: nil)
        case "notify_gcode_response":
            if let line = notification.params?[0]?.stringValue { publish(.console(line)) }
        case "notify_filelist_changed":
            let change = notification.params?[0]
            publish(.filesChanged(
                action: change?["action"]?.stringValue ?? "",
                file: change?["item"].flatMap { RemoteFile(moonraker: $0) }
            ))
        default:
            publish(.vendor(name: notification.method, payload: notification.params))
        }
    }

    private func apply(_ diff: [String: JSONValue], eventTime: Double?) {
        replaceState(klipper.merging(diff, eventTime: eventTime))
    }

    private func replaceState(_ state: KlipperState) {
        let previousFirmware = currentSnapshot.firmware
        klipper = state
        currentSnapshot = state.snapshot
        if currentSnapshot.firmware != previousFirmware { publish(.firmware(currentSnapshot.firmware)) }
        snapshotBroadcast.yield(currentSnapshot)
    }

    private func updateCapabilities() {
        var updated = Self.baseCapabilities
        if components.contains("webcam") { updated.insert(.webcams) }
        if components.contains("history") { updated.insert(.jobHistory) }
        if objectNames.contains(KlipperObjects.excludeObject) { updated.insert(.excludingObjects) }
        guard updated != capabilities else { return }
        capabilities = updated
        publish(.capabilities(updated))
    }

    private func setIdentity(_ newIdentity: PrinterIdentity) {
        guard newIdentity != identity else { return }
        identity = newIdentity
        publish(.identity(newIdentity))
    }

    // MARK: - Streams

    public func snapshots() -> AsyncStream<PrinterSnapshot> {
        snapshotBroadcast.subscribe(startingWith: currentSnapshot)
    }

    public func events() -> AsyncStream<PrinterEvent> {
        eventBroadcast.subscribe()
    }

    private func publish(_ event: PrinterEvent) {
        eventBroadcast.yield(event)
    }

    private func setConnectionState(_ state: ConnectionState) {
        guard state != connectionState else { return }
        connectionState = state
        publish(.connection(state))
    }

    // MARK: - Requests

    /// Calls any Moonraker JSON-RPC method on the live connection: the escape hatch
    /// for what the capabilities don't cover.
    public func call(_ method: String, params: JSONValue? = nil) async throws -> JSONValue {
        guard let connection else { throw PrinterError.notConnected }
        return try await connection.call(method, params: params, timeout: configuration.requestTimeout)
    }

    private func callExpectingOK(_ method: String, params: JSONValue? = nil) async throws {
        _ = try await call(method, params: params)
    }

    func serverInfo() async throws -> ServerInfo {
        ServerInfo(try await call("server.info"))
    }

    func printerInfo() async throws -> PrinterInfo {
        PrinterInfo(try await call("printer.info"))
    }

    func listObjects() async throws -> [String] {
        try await call("printer.objects.list")["objects"]?.arrayValue?.compactMap(\.stringValue) ?? []
    }

    func files(root: String) async throws -> [RemoteFile] {
        let result = try await call("server.files.list", params: ["root": .string(root)])
        guard let entries = result.arrayValue else { throw PrinterError.decoding("server.files.list didn't return a list") }
        return entries.compactMap { RemoteFile(moonraker: $0) }
    }

    // MARK: FileUploading

    public func files() async throws -> [RemoteFile] {
        try await files(root: "gcodes").sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    public func deleteFile(_ path: String) async throws {
        try await callExpectingOK("server.files.delete_file", params: ["path": .string("gcodes/" + path)])
    }

    /// Uploads to the `gcodes` root with `POST /server/files/upload` (multipart),
    /// with a SHA-256 checksum where available. With `options.startPrint`, Moonraker
    /// starts the print once the upload lands: run the preflight checklist first (D-17).
    public func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        let checksum = options.verifyChecksum ? Checksum.sha256Hex(data) : nil

        var form = MultipartForm()
        form.addField("root", "gcodes")
        if let folder = options.folder { form.addField("path", folder) }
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
            if response.status == 422, checksum != nil { throw PrinterError.checksumMismatch(message) }
            throw PrinterError.fromHTTP(status: response.status, message: message)
        }
        let json: JSONValue
        do {
            json = try JSONValue(parsing: response.body)
        } catch {
            throw PrinterError.decoding("Upload reply isn't JSON")
        }
        return try UploadResult(moonraker: json, checksum: checksum)
    }

    // MARK: JobControlling, EmergencyStopping

    public func startPrint(_ path: String) async throws {
        try await callExpectingOK("printer.print.start", params: ["filename": .string(path)])
    }

    public func pausePrint() async throws { try await callExpectingOK("printer.print.pause") }
    public func resumePrint() async throws { try await callExpectingOK("printer.print.resume") }
    public func cancelPrint() async throws { try await callExpectingOK("printer.print.cancel") }

    /// `printer.emergency_stop`: Klipper shuts down at once, ahead of anything queued.
    public func emergencyStop() async throws { try await callExpectingOK("printer.emergency_stop") }

    // MARK: TemperatureControlling

    public func setTargetTemperature(_ celsius: Double, for heater: Heater.ID) async throws {
        guard celsius.isFinite, celsius >= 0 else { throw PrinterError.unsupported("Target \(celsius) °C") }
        guard KlipperObjects.heaterRole(heater) != nil else { throw PrinterError.unsupported("No heater \(heater)") }
        let target = Int(celsius.rounded())
        try await sendGCode("SET_HEATER_TEMPERATURE HEATER=\(KlipperObjects.heaterParameter(heater)) TARGET=\(target)")
    }

    // MARK: MotionControlling

    public func home(_ axes: Set<Axis>) async throws {
        let names = Axis.allCases.filter(axes.contains).map { $0.rawValue.uppercased() }
        try await sendGCode((["G28"] + names).joined(separator: " "))
    }

    public func jog(_ axis: Axis, by distance: Double, speed: Double?) async throws {
        guard distance.isFinite, distance != 0 else { return }
        let feed = Int(((speed ?? (axis == .z ? 10 : 100)) * 60).rounded())
        try await sendGCode("""
        SAVE_GCODE_STATE NAME=_forge_jog
        G91
        G1 \(axis.rawValue.uppercased())\(Self.format(distance)) F\(feed)
        RESTORE_GCODE_STATE NAME=_forge_jog
        """)
    }

    public func disableMotors() async throws {
        try await sendGCode("M84")
    }

    /// Klipper's default `min_extrude_temp`; the firmware checks its own value too.
    static let minimumExtrudeTemperature = 170.0

    public func extrude(_ length: Double, speed: Double?) async throws {
        guard length.isFinite, length != 0 else { return }
        if let nozzle = currentSnapshot.heater(role: .nozzle(0))?.actual, nozzle < Self.minimumExtrudeTemperature {
            throw PrinterError.notAllowed("The nozzle is too cold to extrude.")
        }
        let feed = Int(((speed ?? 5) * 60).rounded())
        try await sendGCode("""
        SAVE_GCODE_STATE NAME=_forge_extrude
        M83
        G1 E\(Self.format(length)) F\(feed)
        RESTORE_GCODE_STATE NAME=_forge_extrude
        """)
    }

    // MARK: GCodeConsole

    /// Runs G-code with `printer.gcode.script`; returns when Klipper has finished it.
    public func sendGCode(_ script: String) async throws {
        try await callExpectingOK("printer.gcode.script", params: ["script": .string(script)])
    }

    // MARK: MacroRunning

    /// Macros from `gcode_macro` objects; names starting with `_` are hidden by convention.
    public func macros() async throws -> [Macro] {
        let names = objectNames.isEmpty ? try await listObjects() : objectNames
        return names.compactMap { name in
            guard name.hasPrefix("gcode_macro ") else { return nil }
            let macro = String(name.dropFirst("gcode_macro ".count))
            return macro.hasPrefix("_") ? nil : Macro(name: macro)
        }
        .sorted { $0.name < $1.name }
    }

    public func runMacro(_ name: String, parameters: [String: String]) async throws {
        guard Self.isToken(name), parameters.keys.allSatisfy(Self.isToken), parameters.values.allSatisfy(Self.isToken) else {
            throw PrinterError.unsupported("Macro names and parameters can't contain spaces or line breaks")
        }
        let arguments = parameters.sorted { $0.key < $1.key }.map { "\($0.key.uppercased())=\($0.value)" }
        try await sendGCode(([name.uppercased()] + arguments).joined(separator: " "))
    }

    public var recoveryActions: [RecoveryAction] { [.firmwareRestart, .hostRestart] }

    public func perform(_ action: RecoveryAction) async throws {
        switch action {
        case .firmwareRestart: try await callExpectingOK("printer.firmware_restart")
        case .hostRestart: try await callExpectingOK("printer.restart")
        }
    }

    // MARK: Webcams, ExcludingObjects, JobHistory

    public func webcams() async throws -> [Webcam] {
        let base = configuration.endpoint.baseURL
        return try await call("server.webcams.list")["webcams"]?.arrayValue?.compactMap { Webcam(moonraker: $0, base: base) } ?? []
    }

    public func excludeObject(_ name: String) async throws {
        guard Self.isToken(name) else { throw PrinterError.unsupported("Object names can't contain spaces or line breaks") }
        try await sendGCode("EXCLUDE_OBJECT NAME=\(name)")
    }

    public func history(limit: Int) async throws -> [JobRecord] {
        let reply = try await call("server.history.list", params: ["limit": .number(Double(max(1, limit))), "order": "desc"])
        return reply["jobs"]?.arrayValue?.compactMap { JobRecord(moonraker: $0) } ?? []
    }

    // MARK: LogReading

    /// The `logs` root (`klippy.log`, `moonraker.log` and their rotations), newest first.
    public func logFiles() async throws -> [RemoteFile] {
        try await files(root: "logs").sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    /// `GET /server/files/logs/<path>`, with `Range: bytes=-N` for the end of a long log.
    /// A host that ignores the range sends the whole file, which is cut to the same tail.
    public func readLog(_ path: String, lastBytes: Int?) async throws -> LogText {
        let response = try await getLog(path, range: lastBytes.map { "bytes=-\(max(1, $0))" })
        var body = response.body
        var total = Self.totalBytes(fromContentRange: Self.header("Content-Range", in: response.headers))
        var isTail = response.status == 206
        if response.status == 200 {
            total = body.count
            if let lastBytes, body.count > lastBytes {
                body = body.suffix(lastBytes)
                isTail = true
            }
        }
        if isTail, total == body.count { isTail = false }
        return LogText(path: path, text: String(decoding: body, as: UTF8.self), totalBytes: total, isTail: isTail,
                       offset: total.map { $0 - body.count })
    }

    /// `GET /server/files/logs/<path>` with `Range: bytes=a-b`; a host that ignores the range
    /// sends the whole file, which is cut to the same bytes.
    public func readLog(_ path: String, bytes: Range<Int>) async throws -> LogText {
        let lower = max(0, bytes.lowerBound), upper = max(lower, bytes.upperBound)
        guard upper > lower else { return LogText(path: path, text: "", offset: lower) }
        let response = try await getLog(path, range: "bytes=\(lower)-\(upper - 1)")
        if response.status == 206 {
            let range = Self.header("Content-Range", in: response.headers)
            return LogText(path: path, text: String(decoding: response.body, as: UTF8.self), totalBytes: Self.totalBytes(fromContentRange: range),
                           offset: Self.firstByte(fromContentRange: range) ?? lower)
        }
        let body = response.body
        let from = min(lower, body.count), to = min(upper, body.count)
        return LogText(path: path, text: String(decoding: body[body.startIndex + from..<body.startIndex + to], as: UTF8.self),
                       totalBytes: body.count, offset: from)
    }

    /// The file as Moonraker serves it, for a browser on the same network.
    public nonisolated func logURL(_ path: String) -> URL? {
        configuration.endpoint.httpURL(path: "/server/files/logs/" + Self.encodedPath(path))
    }

    private func getLog(_ path: String, range: String?) async throws -> HTTPResponse {
        var headers = authHeaders
        if let range { headers["Range"] = range }
        let request = HTTPRequest(method: "GET", url: configuration.endpoint.httpURL(path: "/server/files/logs/" + Self.encodedPath(path)), headers: headers)
        let response = try await withTimeout(configuration.uploadTimeout, method: "readLog") { [http] in
            try await http.send(request)
        }
        guard (200..<300).contains(response.status) else {
            throw PrinterError.fromHTTP(status: response.status, message: Self.errorMessage(from: response.body))
        }
        return response
    }

    private static func encodedPath(_ path: String) -> String {
        path.split(separator: "/").map {
            String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/?#"))) ?? String($0)
        }.joined(separator: "/")
    }

    /// `bytes 100-199/2000` → 100.
    static func firstByte(fromContentRange value: String?) -> Int? {
        guard let value, let dash = value.firstIndex(of: "-") else { return nil }
        let start = value[..<dash].split(separator: " ").last
        return start.flatMap { Int($0) }
    }

    /// `bytes 100-199/2000` → 2000.
    static func totalBytes(fromContentRange value: String?) -> Int? {
        guard let value, let slash = value.lastIndex(of: "/") else { return nil }
        return Int(value[value.index(after: slash)...].trimmingCharacters(in: .whitespaces))
    }

    static func header(_ name: String, in headers: [String: String]) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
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
        let text = String(decoding: body.prefix(500), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.hasPrefix("<") ? "" : text
    }

    /// One G-code word: no whitespace, no comment characters.
    static func isToken(_ value: String) -> Bool {
        !value.isEmpty && !value.contains { $0.isWhitespace || $0 == ";" || $0 == "#" }
    }

    /// `10`, `-0.5`: no trailing zeros, no exponent.
    static func format(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        var text = String(format: "%.3f", value)
        while text.hasSuffix("0") { text.removeLast() }
        return text
    }
}

/// PrinterKit's own identity, the default `ClientInfo`.
public enum PrinterKitInfo {
    public static let version = "0.2.0"
    public static let url = "https://github.com/h3ckman/forge-ios"
}
