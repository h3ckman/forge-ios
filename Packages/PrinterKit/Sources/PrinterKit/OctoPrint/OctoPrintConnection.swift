// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A printer through OctoPrint's REST API and its push socket, written from
/// OctoPrint's published API documentation (see `README.md` beside this file).
///
/// On `connect()` it reads `/api/version` (which checks the API key) and
/// `/api/connection` (the printer profile), logs in passively with the key to get
/// a session, opens the SockJS raw WebSocket (`/sockjs/websocket`), subscribes,
/// and authenticates the socket. `current` and `history` pushes become the neutral
/// snapshot. If the socket drops it reconnects with backoff and logs in again.
///
/// OctoPrint has no stop that bypasses the serial queue (`M112` goes through it),
/// so this connector doesn't adopt `EmergencyStopping` (forge D-39).
public actor OctoPrintConnection: PrinterConnection, FileUploading, JobControlling, TemperatureControlling,
    MotionControlling, GCodeConsole, Webcams, JobHistory
{
    public struct Configuration: Sendable {
        public var endpoint: PrinterEndpoint
        /// An application key from AppKeys (`OctoPrintAppKeys`) or the person's
        /// user settings.
        public var apiKey: String
        public var requestTimeout: Duration
        public var uploadTimeout: Duration
        public var reconnect: ReconnectPolicy

        public init(
            endpoint: PrinterEndpoint,
            apiKey: String,
            requestTimeout: Duration = .seconds(10),
            uploadTimeout: Duration = .seconds(600),
            reconnect: ReconnectPolicy = ReconnectPolicy()
        ) {
            self.endpoint = endpoint
            self.apiKey = apiKey
            self.requestTimeout = requestTimeout
            self.uploadTimeout = uploadTimeout
            self.reconnect = reconnect
        }
    }

    public nonisolated let configuration: Configuration
    private let transport: any Transport
    private let http: any HTTPClient

    private var link: (any TransportConnection)?
    private var monitorTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var wantsConnection = false
    /// Bumped for every socket, so a stale monitor can tell it's stale.
    private var generation = 0
    /// The print OctoPrint said is done or being cancelled, until the next one starts or the
    /// socket is a new one: the state itself only says that nothing prints any more.
    private var endedPrint: EndedPrint?

    private struct EndedPrint {
        var file: String?
        var state: JobState
        /// Why, in the printer's words, when it wasn't a person who cancelled it.
        var firmwareError: String?
    }

    public private(set) var connectionState: ConnectionState = .disconnected
    public private(set) var identity = PrinterIdentity(connector: .octoPrint)
    public let capabilities: Set<PrinterCapability> = [
        .fileUploading, .jobControlling, .temperatureControlling, .motionControlling, .gcodeConsole, .webcams, .jobHistory,
    ]
    public private(set) var currentSnapshot = PrinterSnapshot()

    private let snapshotBroadcast = Broadcast<PrinterSnapshot>(bufferSize: 64)
    private let eventBroadcast = Broadcast<PrinterEvent>(bufferSize: 256)

    /// Marlin's default `EXTRUDE_MINTEMP`; the firmware checks its own value too.
    static let minimumExtrudeTemperature = 170.0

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
        guard link == nil, reconnectTask == nil else { return }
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
        generation += 1
        let open = link
        link = nil
        await open?.close()
        setConnectionState(.disconnected)
    }

    private func establish() async throws {
        let version = try await request("GET", "/api/version")
        var newIdentity = identity
        if let server = version?["server"]?.stringValue { newIdentity.host = "OctoPrint \(server)" }
        if let connection = try? await request("GET", "/api/connection") {
            // 2.x has no current profile while the serial port is closed.
            let profileID = connection["current"]?["printerProfile"]?.stringValue
                ?? connection["options"]?["printerProfilePreference"]?.stringValue
            let profiles = connection["options"]?["printerProfiles"]?.arrayValue ?? []
            newIdentity.printerModel = profiles.first { $0["id"]?.stringValue == profileID }?["name"]?.stringValue
            if let state = connection["current"]?["state"]?.stringValue {
                updateFirmware(Self.firmwareState(text: state, flags: nil))
            }
        }
        setIdentity(newIdentity)

        let auth = try await login()
        let socket = try await transport.connect(TransportRequest(
            url: configuration.endpoint.webSocketURL(path: "/sockjs/websocket"),
            headers: ["X-Api-Key": configuration.apiKey]
        ))
        guard wantsConnection else {
            await socket.close()
            throw PrinterError.cancelled
        }
        do {
            // Subscribe before authenticating, so the socket never sends more than asked.
            try await socket.send(Self.encode(["subscribe": ["state": ["logs": true, "messages": false], "events": true, "plugins": false]]))
            try await socket.send(Self.encode(["auth": .string(auth)]))
        } catch {
            await socket.close()
            throw error
        }

        generation += 1
        let current = generation
        link = socket
        setConnectionState(.connected)
        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                let text: String
                do { text = try await socket.receive() } catch { break }
                await self?.handle(frame: text)
            }
            await self?.socketEnded(generation: current)
        }
    }

    /// A passive login with the API key: returns `"user:session"` for the socket.
    private func login() async throws -> String {
        guard let reply = try await request("POST", "/api/login", json: ["passive": true]),
              let name = reply["name"]?.stringValue, let session = reply["session"]?.stringValue
        else { throw PrinterError.decoding("Login reply has no name or session") }
        return "\(name):\(session)"
    }

    private func socketEnded(generation ended: Int) async {
        guard ended == generation else { return }
        link = nil
        monitorTask = nil
        guard wantsConnection else {
            setConnectionState(.disconnected)
            return
        }
        guard reconnectTask == nil else { return }
        reconnectTask = Task { [weak self] in await self?.reconnectLoop() }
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
            do { try await Task.sleep(for: delay) } catch { return }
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

    // MARK: - Push messages

    func handle(frame text: String) async {
        for message in Self.messages(in: text) {
            guard let (type, payload) = message.objectValue?.first else { continue }
            switch type {
            case "connected":
                if let version = payload["display_version"]?.stringValue ?? payload["version"]?.stringValue {
                    var newIdentity = identity
                    newIdentity.host = "OctoPrint \(version)"
                    setIdentity(newIdentity)
                }
            case "current":
                apply(current: payload)
            case "history":
                apply(current: payload, isHistory: true)
            case "event":
                handle(event: payload["type"]?.stringValue ?? "", payload: payload["payload"])
            case "reauthRequired":
                if let auth = try? await login() {
                    try? await link?.send(Self.encode(["auth": .string(auth)]))
                }
            default:
                publish(.vendor(name: type, payload: payload))
            }
        }
    }

    private func handle(event type: String, payload: JSONValue?) {
        switch type {
        case "FirmwareData":
            var newIdentity = identity
            newIdentity.firmware = payload?["name"]?.stringValue
            setIdentity(newIdentity)
        case "PrintStarted":
            endedPrint = nil
            publish(.vendor(name: type, payload: payload))
        case "PrintDone":
            endedPrint = EndedPrint(file: payload?["path"]?.stringValue, state: .complete)
            publish(.vendor(name: type, payload: payload))
        case "PrintCancelling":
            let error = payload?["firmwareError"]?.stringValue
            endedPrint = EndedPrint(file: payload?["path"]?.stringValue, state: error == nil ? .cancelled : .error, firmwareError: error)
            publish(.vendor(name: type, payload: payload))
        case "UpdatedFiles", "FileAdded", "FileRemoved", "FolderAdded", "FolderRemoved":
            publish(.filesChanged(action: type, file: payload?["path"]?.stringValue.map { RemoteFile(path: $0, location: payload?["storage"]?.stringValue) }))
        default:
            publish(.vendor(name: type, payload: payload))
        }
    }

    /// Applies a `current` or `history` payload. A new socket starts with a `history`,
    /// whose console lines (up to 300) are old: they aren't events, and would push newer
    /// ones, such as `.connection(.connected)`, out of the stream's buffer.
    func apply(current payload: JSONValue, isHistory: Bool = false) {
        if isHistory { endedPrint = nil }
        var snapshot = currentSnapshot
        let flags = payload["state"]?["flags"]
        let text = payload["state"]?["text"]?.stringValue ?? ""
        // Empty when all is well.
        let error = payload["state"]?["error"]?.stringValue.flatMap { $0.isEmpty ? nil : $0 }
        if payload["state"] != nil {
            // Some states already name the error ("Error: …").
            let missing = error.flatMap { text.contains($0) ? nil : $0 }
            snapshot.firmware = Self.firmwareState(text: missing.map { "\(text): \($0)" } ?? text, flags: flags)
        }

        let completion = payload["progress"]?["completion"]?.doubleValue
        snapshot.progress = completion.map { min(1, max(0, $0 / 100)) }

        let file = payload["job"]?["file"]
        let fileName = (file?["path"] ?? file?["name"])?.stringValue
        if payload["job"] != nil || flags != nil {
            let job = PrintJob(
                state: Self.jobState(flags: flags, completion: completion, hasFile: fileName != nil),
                file: fileName,
                elapsed: payload["progress"]?["printTime"]?.doubleValue,
                printingTime: payload["progress"]?["printTime"]?.doubleValue,
                timeLeft: payload["progress"]?["printTimeLeft"]?.doubleValue,
                message: error
            )
            snapshot.job = ended(job, after: snapshot.job, flags: flags, isHistory: isHistory)
        }

        // Temperatures come as a list of readings; the newest one wins. Pushes
        // without readings keep the last ones. A chamber the printer doesn't have is
        // listed too, without a temperature or a target.
        if let reading = payload["temps"]?.arrayValue?.last?.objectValue {
            snapshot.heaters = reading.compactMap { key, value -> Heater? in
                let actual = value["actual"]?.doubleValue, target = value["target"]?.doubleValue
                guard let role = Self.heaterRole(key), actual != nil || target != nil else { return nil }
                return Heater(id: key, role: role, name: key, actual: actual, target: target)
            }
            .sorted { HeaterRole.ordered($0.role, $1.role) }
        }

        for (key, value) in payload.objectValue ?? [:] where key != "logs" && key != "messages" {
            snapshot.vendorRaw[key] = value
        }
        if !isHistory {
            for line in payload["logs"]?.arrayValue?.compactMap(\.stringValue) ?? [] { publish(.console(line)) }
        }
        replace(snapshot)
    }

    /// `job` as pushed, with how it ended: OctoPrint's flags say that a print stopped, not
    /// that it was cancelled or failed. `before` is the job of the last push. With a
    /// `history` that push came on an earlier socket, so its print may have ended any way.
    private func ended(_ job: PrintJob, after before: PrintJob?, flags: JSONValue?, isHistory: Bool) -> PrintJob {
        let wasActive = before?.state == .printing || before?.state == .paused
        // OctoPrint drops the file when the port closes.
        let file = job.file ?? (wasActive ? before?.file : nil)
        var job = job
        if flags?["cancelling"]?.boolValue == true {
            // Not over yet, so still what it was.
            if let before, wasActive { job.state = before.state }
        } else if job.state == .printing || job.state == .paused {
            return job
        } else if let endedPrint, file != nil, file == endedPrint.file, endedPrint.state != .complete || job.file == nil {
            // While OctoPrint still has the file, its completion says that a print is done.
            job.state = endedPrint.state
            job.file = file
            job.message = endedPrint.firmwareError
        } else if flags?["closedOrError"]?.boolValue == true || flags?["error"]?.boolValue == true,
                  wasActive && !isHistory || before?.state == .error {
            // No print outlives its port.
            job.state = .error
            job.file = before?.file
        }
        return job
    }

    private func updateFirmware(_ state: FirmwareState) {
        var snapshot = currentSnapshot
        snapshot.firmware = state
        replace(snapshot)
    }

    private func replace(_ snapshot: PrinterSnapshot) {
        let previous = currentSnapshot
        currentSnapshot = snapshot
        if snapshot.firmware != previous.firmware { publish(.firmware(snapshot.firmware)) }
        snapshotBroadcast.yield(snapshot)
    }

    private func setIdentity(_ newIdentity: PrinterIdentity) {
        guard newIdentity != identity else { return }
        identity = newIdentity
        publish(.identity(newIdentity))
    }

    // MARK: - Mapping

    static func firmwareState(text: String, flags: JSONValue?) -> FirmwareState {
        let message = text.isEmpty ? nil : text
        if let flags {
            if flags["error"]?.boolValue == true { return .halted(message: message) }
            if flags["operational"]?.boolValue == true { return .ready }
            if flags["closedOrError"]?.boolValue == true { return .disconnected(message: message) }
            return .starting(message: message)
        }
        // `/api/connection` gives only the text.
        let lower = text.lowercased()
        if lower.contains("error") { return .halted(message: message) }
        if lower.hasPrefix("offline") || lower == "closed" { return .disconnected(message: message) }
        if lower.contains("connecting") || lower.contains("detecting") || lower.contains("opening") { return .starting(message: message) }
        return lower.isEmpty ? .unknown : .ready
    }

    static func jobState(flags: JSONValue?, completion: Double?, hasFile: Bool) -> JobState {
        if flags?["cancelling"]?.boolValue == true { return .printing }
        // While it's pausing, `printing` stays on and OctoPrint ignores a resume, so that
        // isn't paused yet.
        if flags?["paused"]?.boolValue == true { return .paused }
        if flags?["printing"]?.boolValue == true { return .printing }
        if hasFile, let completion, completion >= 100 { return .complete }
        return .idle
    }

    /// `tool0` → nozzle 0, `bed`, `chamber`; `time` and anything else aren't heaters.
    package static func heaterRole(_ key: String) -> HeaterRole? {
        if key == "bed" { return .bed }
        if key == "chamber" { return .chamber }
        if key.hasPrefix("tool"), let n = Int(key.dropFirst(4)) { return .nozzle(n) }
        return nil
    }

    /// The JSON messages in a frame. The raw WebSocket sends one plain JSON object
    /// per frame; SockJS framing (`o`, `h`, `a[…]`) is accepted too, in case a proxy
    /// serves the framed transport.
    package static func messages(in text: String) -> [JSONValue] {
        if text.first == "{", let value = try? JSONValue(parsing: Data(text.utf8)) { return [value] }
        if text.first == "a", let array = try? JSONValue(parsing: Data(text.dropFirst().utf8)).arrayValue {
            return array.compactMap { $0.stringValue.flatMap { try? JSONValue(parsing: Data($0.utf8)) } ?? $0.objectValue.map(JSONValue.object) }
        }
        return []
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

    // MARK: - REST

    /// Sends a request with the API key; returns the JSON body (nil for 204) or
    /// throws a typed error.
    @discardableResult
    func request(_ method: String, _ path: String, json: JSONValue? = nil) async throws -> JSONValue? {
        var headers = ["X-Api-Key": configuration.apiKey]
        var body = Data()
        if let json {
            headers["Content-Type"] = "application/json"
            body = try json.encoded()
        }
        let request = HTTPRequest(method: method, url: configuration.endpoint.httpURL(path: path), headers: headers, body: body)
        let response = try await withTimeout(configuration.requestTimeout, method: "\(method) \(path)") { [http] in
            try await http.send(request)
        }
        return try Self.decode(response)
    }

    static func decode(_ response: HTTPResponse) throws -> JSONValue? {
        guard (200..<300).contains(response.status) else {
            throw PrinterError.fromHTTP(status: response.status, message: errorMessage(from: response.body))
        }
        guard !response.body.isEmpty else { return nil }
        return try? JSONValue(parsing: response.body)
    }

    static func errorMessage(from body: Data) -> String {
        if let json = try? JSONValue(parsing: body), let message = json["error"]?.stringValue {
            return message
        }
        let text = String(decoding: body.prefix(500), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        // A web server's HTML error page says nothing the status doesn't.
        return text.hasPrefix("<") ? "" : text
    }

    static func encode(_ value: JSONValue) throws -> String {
        String(decoding: try value.encoded(), as: UTF8.self)
    }

    // MARK: FileUploading

    public func files() async throws -> [RemoteFile] {
        try await fileEntries().compactMap { entry in
            guard let path = entry["path"]?.stringValue ?? entry["name"]?.stringValue else { return nil }
            return RemoteFile(
                path: path, location: entry["origin"]?.stringValue,
                modified: entry["date"]?.doubleValue.map(Date.init(timeIntervalSince1970:)),
                size: entry["size"]?.intValue
            )
        }
        .sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    /// Every machine-code file in local storage, folders flattened.
    private func fileEntries() async throws -> [JSONValue] {
        let reply = try await request("GET", "/api/files/local?recursive=true")
        // Per location: `{"files": […]}`; newer listings may nest it per storage.
        let top = reply?["files"]?.arrayValue ?? reply?["local"]?["files"]?.arrayValue ?? []
        var result: [JSONValue] = []
        func walk(_ entries: [JSONValue]) {
            for entry in entries {
                if entry["type"]?.stringValue == "folder" {
                    walk(entry["children"]?.arrayValue ?? [])
                } else if entry["type"]?.stringValue == "machinecode" || entry["type"] == nil {
                    result.append(entry)
                }
            }
        }
        walk(top)
        return result
    }

    /// `POST /api/files/local` (multipart). With `options.startPrint` OctoPrint
    /// selects and starts the file once it lands: run the preflight first (D-17).
    /// OctoPrint doesn't take a checksum.
    public func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        var form = MultipartForm()
        form.addFile("file", filename: filename, contentType: "application/octet-stream", data: data)
        if let folder = options.folder { form.addField("path", folder) }
        if options.startPrint {
            form.addField("select", "true")
            form.addField("print", "true")
        }
        let request = HTTPRequest(
            method: "POST",
            url: configuration.endpoint.httpURL(path: "/api/files/local"),
            headers: ["X-Api-Key": configuration.apiKey, "Content-Type": form.contentType],
            body: form.finished()
        )
        let response = try await withTimeout(configuration.uploadTimeout, method: "upload") { [http] in
            try await http.send(request)
        }
        guard let reply = try Self.decode(response) else { throw PrinterError.decoding("Upload reply is empty") }
        // 1.x: `{"files": {"local": {…}}}`; the current docs: `{"file": {…}}`.
        guard let item = reply["files"]?["local"] ?? reply["file"],
              let path = (item["path"] ?? item["name"])?.stringValue
        else { throw PrinterError.decoding("Upload reply has no file") }
        return UploadResult(
            file: RemoteFile(path: path, location: item["origin"]?.stringValue ?? "local", modified: Date(), size: data.count),
            printStarted: reply["effectivePrint"]?.boolValue ?? false
        )
    }

    public func deleteFile(_ path: String) async throws {
        try await request("DELETE", "/api/files/local/" + encodePathSegments(path))
    }

    // MARK: JobControlling

    /// Selects a file and starts it (`{"command": "select", "print": true}`).
    public func startPrint(_ path: String) async throws {
        try await request("POST", "/api/files/local/" + encodePathSegments(path), json: ["command": "select", "print": true])
    }

    public func pausePrint() async throws { try await request("POST", "/api/job", json: ["command": "pause", "action": "pause"]) }
    public func resumePrint() async throws { try await request("POST", "/api/job", json: ["command": "pause", "action": "resume"]) }
    public func cancelPrint() async throws { try await request("POST", "/api/job", json: ["command": "cancel"]) }

    // MARK: TemperatureControlling

    public func setTargetTemperature(_ celsius: Double, for heater: Heater.ID) async throws {
        guard celsius.isFinite, celsius >= 0 else { throw PrinterError.unsupported("Target \(celsius) °C") }
        let target = JSONValue.number(celsius.rounded())
        switch Self.heaterRole(heater) {
        case .nozzle:
            try await request("POST", "/api/printer/tool", json: ["command": "target", "targets": .object([heater: target])])
        case .bed:
            try await request("POST", "/api/printer/bed", json: ["command": "target", "target": target])
        case .chamber:
            try await request("POST", "/api/printer/chamber", json: ["command": "target", "target": target])
        case .other, nil:
            throw PrinterError.unsupported("No heater \(heater)")
        }
    }

    // MARK: MotionControlling

    public func home(_ axes: Set<Axis>) async throws {
        let names = (axes.isEmpty ? Set(Axis.allCases) : axes)
        let list = Axis.allCases.filter(names.contains).map { JSONValue.string($0.rawValue) }
        try await request("POST", "/api/printer/printhead", json: ["command": "home", "axes": .array(list)])
    }

    public func jog(_ axis: Axis, by distance: Double, speed: Double?) async throws {
        guard distance.isFinite, distance != 0 else { return }
        var body: [String: JSONValue] = ["command": "jog", axis.rawValue: .number(distance)]
        if let speed { body["speed"] = .number((speed * 60).rounded()) }  // mm/min
        try await request("POST", "/api/printer/printhead", json: .object(body))
    }

    public func disableMotors() async throws {
        try await sendGCode("M18")
    }

    public func extrude(_ length: Double, speed: Double?) async throws {
        guard length.isFinite, length != 0 else { return }
        if let nozzle = currentSnapshot.heater(role: .nozzle(0))?.actual, nozzle < Self.minimumExtrudeTemperature {
            throw PrinterError.notAllowed("The nozzle is too cold to extrude.")
        }
        var body: [String: JSONValue] = ["command": "extrude", "amount": .number(length)]
        if let speed { body["speed"] = .number((speed * 60).rounded()) }  // mm/min
        try await request("POST", "/api/printer/tool", json: .object(body))
    }

    // MARK: GCodeConsole

    /// `POST /api/printer/command`. OctoPrint queues the lines and returns at once;
    /// replies arrive as `.console` events from the push socket.
    public func sendGCode(_ script: String) async throws {
        let lines = script.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return }
        try await request("POST", "/api/printer/command", json: ["commands": .array(lines.map(JSONValue.string))])
    }

    // MARK: Webcams

    /// The cameras from `/api/settings`: the `webcam.webcams` list where the host has
    /// one (1.9 and later), otherwise the single classic webcam. With no camera set up the
    /// list still has an entry, without addresses: that's no camera.
    public func webcams() async throws -> [Webcam] {
        guard let webcam = try await request("GET", "/api/settings")?["webcam"] else { return [] }
        let base = configuration.endpoint.baseURL
        if let list = webcam["webcams"]?.arrayValue, !list.isEmpty {
            return list.compactMap { entry in
                guard let name = entry["name"]?.stringValue else { return nil }
                let compat = entry["compat"]
                let stream = Webcam.resolve((compat?["stream"] ?? entry["extras"]?["stream"])?.stringValue, against: base)
                let snapshot = Webcam.resolve((compat?["snapshot"] ?? entry["extras"]?["snapshot"])?.stringValue, against: base)
                guard stream != nil || snapshot != nil else { return nil }
                return Webcam(
                    name: entry["displayName"]?.stringValue ?? name,
                    streamURL: stream,
                    snapshotURL: snapshot,
                    flipHorizontal: entry["flipH"]?.boolValue ?? false,
                    flipVertical: entry["flipV"]?.boolValue ?? false,
                    rotation: entry["rotate90"]?.boolValue == true ? 270 : 0,
                    aspectRatio: compat?["streamRatio"]?.stringValue,
                    service: entry["provider"]?.stringValue
                )
            }
        }
        let stream = (webcam["streamUrl"] ?? webcam["stream"])?.stringValue
        guard stream?.isEmpty == false else { return [] }
        return [Webcam(
            name: "webcam",
            streamURL: Webcam.resolve(stream, against: base),
            snapshotURL: Webcam.resolve((webcam["snapshotUrl"] ?? webcam["snapshot"])?.stringValue, against: base),
            isEnabled: webcam["webcamEnabled"]?.boolValue ?? true,
            flipHorizontal: webcam["flipH"]?.boolValue ?? false,
            flipVertical: webcam["flipV"]?.boolValue ?? false,
            // OctoPrint's rotate90 turns the image 90° counter-clockwise.
            rotation: webcam["rotate90"]?.boolValue == true ? 270 : 0,
            aspectRatio: webcam["streamRatio"]?.stringValue
        )]
    }

    // MARK: JobHistory

    /// OctoPrint keeps no job log, only each file's last print (`prints.last`).
    public func history(limit: Int) async throws -> [JobRecord] {
        let records = try await fileEntries().compactMap { entry -> JobRecord? in
            guard let path = entry["path"]?.stringValue ?? entry["name"]?.stringValue,
                  let last = (entry["prints"] ?? entry["print"])?["last"], last.objectValue != nil
            else { return nil }
            return JobRecord(
                id: path, file: path,
                state: last["success"]?.boolValue == true ? .complete : .error,
                ended: last["date"]?.doubleValue.map(Date.init(timeIntervalSince1970:)),
                printingTime: last["printTime"]?.doubleValue
            )
        }
        return Array(records.sorted { ($0.ended ?? .distantPast) > ($1.ended ?? .distantPast) }.prefix(max(1, limit)))
    }
}
