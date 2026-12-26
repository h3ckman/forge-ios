// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
import PrinterKit
@testable import PrinterKitConformance

/// The recorder, with recorded sessions standing in for the printer host: recording a
/// replay must give a session that plays back the same.
@Suite("Session recorder")
struct SessionRecorderTests {
    // MARK: - Recording a replay

    /// Records `session` as `pk-probe --record` does, and returns what the host was sent too.
    /// `delay` holds up each message from the host.
    func record(
        _ session: RecordedSession,
        allowing access: SessionRecorder.Access = .reads,
        endpoint: String? = nil,
        apiKey: String = "test-key",
        delay: Duration = .zero,
        commands: (@Sendable (any PrinterConnection) async throws -> Void)? = nil
    ) async throws -> (json: JSONValue, host: ReplayServer) {
        let host = ReplayServer(session: session)
        let address = try PrinterEndpoint(endpoint ?? (session.connector == .octoPrint ? "http://octopi.local" : "http://printer.local:7125"))
        let recorder = try SessionRecorder(
            connector: session.connector, endpoint: address, allowing: access,
            transport: SlowTransport(delay: delay, transport: host), http: host
        )
        let connection = try Self.connection(session.connector, endpoint: address, apiKey: apiKey, transport: recorder, http: recorder, reconnect: .never)
        try await connection.connect()
        try await Self.waitUntilRead(host)
        let json = try await recorder.session(from: connection, watching: .zero, source: "A replay", description: "A test", commands: commands)
        await connection.disconnect()
        return (json, host)
    }

    /// Returns once the connection has read everything the replay sent.
    static func waitUntilRead(_ host: ReplayServer) async throws {
        try #require(await eventually(timeout: .seconds(30)) { await host.isReadToTheEnd() }, "the replay was never read to its end")
    }

    static func connection(
        _ connector: ConnectorID, endpoint: PrinterEndpoint, apiKey: String,
        transport: any Transport, http: any HTTPClient, reconnect: ReconnectPolicy
    ) throws -> any PrinterConnection {
        switch connector {
        case .octoPrint:
            OctoPrintConnection(
                configuration: .init(endpoint: endpoint, apiKey: apiKey, requestTimeout: .seconds(2), reconnect: reconnect),
                transport: transport, http: http
            )
        case .moonraker:
            MoonrakerConnection(
                configuration: .init(endpoint: endpoint, apiKey: apiKey, requestTimeout: .seconds(2), reconnect: reconnect),
                transport: transport, http: http
            )
        default: throw PrinterError.unsupported("No test connection for \(connector)")
        }
    }

    static func replayed(_ connector: ConnectorID) -> PrinterConformance.Factory {
        { replay, reconnect in
            try connection(
                connector, endpoint: try PrinterEndpoint("http://replay.invalid"), apiKey: "any",
                transport: replay, http: replay, reconnect: reconnect
            )
        }
    }

    /// The commands the whole kit sends, for a host whose commands may be recorded.
    static let kitCommands: @Sendable (any PrinterConnection) async throws -> Void = { connection in
        let files = try #require(connection as? any FileUploading)
        _ = try await files.upload(Data("G28\n".utf8), filename: "conformance.gcode")
        let jobs = try #require(connection as? any JobControlling)
        for step in [jobs.pausePrint, jobs.resumePrint, jobs.cancelPrint] {
            do { try await step() } catch PrinterError.notAllowed { continue }
        }
    }

    @Test("A recorded Moonraker session passes the whole kit", arguments: ["printing", "klippy-startup", "idle"])
    func moonraker(_ name: String) async throws {
        let original = try ConformanceTests.session("moonraker", name)
        let json = try await record(original).json
        let recorded = try RecordedSession(json: json, name: name)
        let report = await PrinterConformance.run(recorded, make: Self.replayed(.moonraker))
        #expect(report.isPassing, "\(report)")
        expectSameReadings(recorded, original)
    }

    @Test("A recorded OctoPrint session connects and reports the same", arguments: ConformanceTests.octoPrintRecordings)
    func octoPrint(_ name: String) async throws {
        let original = try ConformanceTests.session("octoprint", name)
        let json = try await record(original).json
        let recorded = try RecordedSession(json: json, name: name)
        let report = await PrinterConformance.runReadOnly(recorded, make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
        expectSameReadings(recorded, original)
        #expect(recorded.expect["upload"] == nil, "a read-only recording has no upload")
    }

    @Test("With its commands recorded, an OctoPrint session passes the whole kit", arguments: ConformanceTests.octoPrintRecordings)
    func octoPrintWithCommands(_ name: String) async throws {
        let json = try await record(try ConformanceTests.session("octoprint", name), allowing: .readsAndCommands, commands: Self.kitCommands).json
        let recorded = try RecordedSession(json: json, name: name)
        #expect(recorded.expect["upload"] == ["path": "conformance.gcode"])
        let report = await PrinterConformance.run(recorded, make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
        #expect(report.passed.contains("upload"))
        #expect(report.passed.contains("job control"))
    }

    @Test("A slow host's session is recorded whole", arguments: [("octoprint", "2-0-3-printing"), ("moonraker", "printing")])
    func slowHost(_ connector: String, _ name: String) async throws {
        let session = try ConformanceTests.session(connector, name)
        let slow = try await record(session, delay: .milliseconds(150)).json
        #expect(try await record(session).json == slow)
    }

    /// `expect` holds what the connector reported: the numbers and states of the
    /// original, whatever became of the names.
    func expectSameReadings(_ recorded: RecordedSession, _ original: RecordedSession) {
        let new = recorded.expect, old = original.expect
        #expect(Set(new["capabilities"]?.arrayValue ?? []) == Set(old["capabilities"]?.arrayValue ?? []))
        #expect(new["snapshot"]?["firmware"] == old["snapshot"]?["firmware"])
        // A session written by hand names only some of what the connector reports.
        if let progress = old["snapshot"]?["progress"] { #expect(new["snapshot"]?["progress"] == progress) }
        #expect(new["snapshot"]?["job"]?["state"] == old["snapshot"]?["job"]?["state"])
        for want in old["snapshot"]?["heaters"]?.arrayValue ?? [] {
            let got = new["snapshot"]?["heaters"]?.arrayValue?.first { $0["role"] == want["role"] }
            #expect(got?["actual"] == want["actual"])
            #expect(got?["target"] == want["target"])
        }
        #expect(new["identity"]?["host"] == old["identity"]?["host"])
        #expect(new["identity"]?["firmware"] == old["identity"]?["firmware"])
    }

    @Test("The host's address may have a path in front; the recording leaves it out")
    func pathPrefix() async throws {
        let host = PrefixedHost(prefix: "/alex/octoprint", replay: ReplayServer(session: try ConformanceTests.session("octoprint", "2-0-3-printing")))
        let endpoint = try PrinterEndpoint("http://printers.example/alex/octoprint")
        let recorder = try SessionRecorder(connector: .octoPrint, endpoint: endpoint, transport: host, http: host)
        let connection = try Self.connection(.octoPrint, endpoint: endpoint, apiKey: "test-key", transport: recorder, http: recorder, reconnect: .never)
        try await connection.connect()
        try await Self.waitUntilRead(host.replay)
        let json = try await recorder.session(from: connection, watching: .zero, source: "A replay", description: "A test")
        await connection.disconnect()
        let paths = json["http"]?.arrayValue?.compactMap { $0["path"]?.stringValue } ?? []
        #expect(paths.contains("/api/version"))
        #expect(!paths.contains { $0.contains("alex") })
    }

    // MARK: - Read only

    @Test("Recording OctoPrint only reads")
    func octoPrintOnlyReads() async throws {
        let host = try await record(try ConformanceTests.session("octoprint", "2-0-3-printing")).host
        var requests: [String] = [], frames: [JSONValue] = []
        for traffic in await host.traffic {
            switch traffic {
            case .http(let request):
                requests.append("\(request.method) \(request.url.path)")
                if request.method == "POST" { #expect(try JSONValue(parsing: request.body) == ["passive": true]) }
            case .frame(let text): frames.append(try JSONValue(parsing: Data(text.utf8)))
            case .open(let request): #expect(request.url.path == "/sockjs/websocket")
            }
        }
        // `POST /api/login` with `passive` only asks who the key belongs to.
        #expect(Set(requests) == ["GET /api/version", "GET /api/connection", "POST /api/login", "GET /api/files/local", "GET /api/settings"])
        #expect(frames.map { Set($0.objectValue?.keys.map { $0 } ?? []) } == [["subscribe"], ["auth"]])
    }

    @Test("Recording Moonraker only reads", arguments: ["printing", "klippy-startup", "idle"])
    func moonrakerOnlyReads(_ name: String) async throws {
        let host = try await record(try ConformanceTests.session("moonraker", name)).host
        let reads: Set<String> = [
            "server.connection.identify", "server.info", "printer.info", "printer.objects.list", "printer.objects.subscribe",
            "server.files.list", "server.webcams.list", "server.history.list",
        ]
        for traffic in await host.traffic {
            switch traffic {
            case .http(let request): Issue.record("sent \(request.method) \(request.url)")
            case .frame(let text):
                let method = try #require(try JSONValue(parsing: Data(text.utf8))["method"]?.stringValue)
                #expect(reads.contains(method), "sent \(method)")
            case .open: continue
            }
        }
    }

    @Test("A read-only recorder refuses every command before it reaches the host", arguments: ["octoprint", "moonraker"])
    func refusesCommands(_ connector: String) async throws {
        let session = try ConformanceTests.session(connector, connector == "octoprint" ? "2-0-3-printing" : "printing")
        let host = ReplayServer(session: session)
        let endpoint = try PrinterEndpoint("http://printer.local")
        let recorder = try SessionRecorder(connector: session.connector, endpoint: endpoint, transport: host, http: host)
        let connection = try Self.connection(session.connector, endpoint: endpoint, apiKey: "test-key", transport: recorder, http: recorder, reconnect: .never)
        try await connection.connect()
        let before = await host.traffic.count

        let jobs = try #require(connection as? any JobControlling)
        let files = try #require(connection as? any FileUploading)
        let heat = try #require(connection as? any TemperatureControlling)
        let motion = try #require(connection as? any MotionControlling)
        let console = try #require(connection as? any GCodeConsole)
        let bed = session.connector == .octoPrint ? "bed" : "heater_bed"
        let commands: [(String, () async throws -> Void)] = [
            ("start", { try await jobs.startPrint("cube.gcode") }), ("pause", jobs.pausePrint),
            ("resume", jobs.resumePrint), ("cancel", jobs.cancelPrint),
            ("upload", { _ = try await files.upload(Data("G28\n".utf8), filename: "a.gcode") }),
            ("delete", { try await files.deleteFile("cube.gcode") }),
            ("heat", { try await heat.setTargetTemperature(60, for: bed) }),
            ("home", { try await motion.home([]) }), ("jog", { try await motion.jog(.x, by: 1, speed: nil) }),
            ("motors off", { try await motion.disableMotors() }), ("console", { try await console.sendGCode("G28") }),
        ]
        for (name, command) in commands {
            await #expect(throws: PrinterError.self, "\(name) went through") { try await command() }
        }
        if let stopper = connection as? any EmergencyStopping {
            await #expect(throws: PrinterError.self) { try await stopper.emergencyStop() }
        }
        #expect(await host.traffic.count == before, "a command reached the host")
        await connection.disconnect()
    }

    // MARK: - Nothing personal

    /// Everything that must not survive a recording. Each is somewhere in the sessions below.
    static let secrets = [
        "SECRETKEY", "SECRETSESSION", "SECRETTOKEN", "SECRETHASH", "alexander", "alex-pi", "alex's", "Alex", "192.168.7.42", "fd00:7::42", "tail1234.ts.net",
        "/home/", "/Users/", "/dev/tty", "usb-Klipper", "wedding", "ring-holder", "cam-secret", "garage", "Wi-Fi", "unknown_field",
    ]

    func expectNothingPersonal(_ json: JSONValue) throws {
        let text = String(decoding: try SessionRecorder.fileData(json), as: UTF8.self)
        for secret in Self.secrets {
            #expect(!text.localizedCaseInsensitiveContains(secret), "the recording holds \(secret)")
        }
    }

    @Test("An OctoPrint recording holds no secrets and nothing personal")
    func octoPrintSecrets() async throws {
        let original = try RecordedSession(json: Self.personalOctoPrint, name: "personal")
        let json = try await record(original, allowing: .readsAndCommands, endpoint: "http://alex-pi.tail1234.ts.net", apiKey: "SECRETKEY") { connection in
            let files = try #require(connection as? any FileUploading)
            _ = try await files.upload(Data("G28\n".utf8), filename: "wedding.gcode", options: UploadOptions(folder: "alex's rings"))
            let jobs = try #require(connection as? any JobControlling)
            try await jobs.startPrint("alex's rings/ring-holder.gcode")
            await #expect(throws: PrinterError.self) { try await jobs.pausePrint() }
        }.json
        try expectNothingPersonal(json)

        // The socket's `auth` is the login's user and session, joined: replaced alike.
        let login = json["http"]?.arrayValue?.first { $0["path"] == "/api/login" }?["body"]
        let user = try #require(login?["name"]?.stringValue), session = try #require(login?["session"]?.stringValue)
        #expect(json["socket"]?["on"]?[0]?["when"] == ["auth": .string("\(user):\(session)")])

        // The same name everywhere: in the listing, the job, the event and the path that started it.
        let file = try #require(json["expect"]?["snapshot"]?["job"]?["file"]?.stringValue)
        #expect(json["http"]?.arrayValue?.contains { $0["path"]?.stringValue == "/api/files/local/" + file } == true)

        let recorded = try RecordedSession(json: json, name: "personal")
        let report = await PrinterConformance.runReadOnly(recorded, make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
    }

    @Test("A Moonraker recording holds no secrets and nothing personal")
    func moonrakerSecrets() async throws {
        let original = try RecordedSession(json: Self.personalMoonraker, name: "personal")
        let json = try await record(original, endpoint: "http://192.168.7.42:7125", apiKey: "SECRETKEY").json
        try expectNothingPersonal(json)
        let recorded = try RecordedSession(json: json, name: "personal")
        let report = await PrinterConformance.run(recorded, make: Self.replayed(.moonraker))
        #expect(report.isPassing, "\(report)")
        let heaters = json["expect"]?["snapshot"]?["heaters"]?.arrayValue ?? []
        #expect(heaters.contains { $0["role"] == "chamber" }, "a chamber stays a chamber, whatever its name was")
    }

    @Test("Empty and missing values stay as they were")
    func emptyValues() async throws {
        let json = try await record(try ConformanceTests.session("octoprint", "2-0-3-idle")).json
        let history = json["socket"]?["on"]?[0]?["push"]?.arrayValue?.compactMap { $0["history"] }.first
        #expect(history?["job"]?["file"]?["name"] == .null)
        #expect(history?["progress"]?["completion"] == .null)
    }

    // MARK: - Fails rather than guesses

    @Test("A connector without recording rules is refused")
    func unknownConnector() throws {
        let host = ReplayServer(session: try ConformanceTests.session("octoprint", "2-0-3-printing"))
        #expect(throws: PrinterError.self) {
            _ = try SessionRecorder(connector: .export, endpoint: try PrinterEndpoint("http://a.invalid"), transport: host, http: host)
        }
    }

    @Test("A connection that dropped can't be recorded")
    func dropped() async throws {
        let session = try ConformanceTests.session("octoprint", "2-0-3-printing")
        let host = ReplayServer(session: session)
        let endpoint = try PrinterEndpoint("http://octopi.local")
        let recorder = try SessionRecorder(connector: .octoPrint, endpoint: endpoint, transport: host, http: host)
        let connection = try Self.connection(.octoPrint, endpoint: endpoint, apiKey: "test-key", transport: recorder, http: recorder, reconnect: .never)
        try await connection.connect()
        await host.dropSockets()
        #expect(await eventually { await connection.connectionState != .connected })
        await #expect(throws: PrinterError.self) { _ = try await recorder.session(from: connection, watching: .zero, source: "A replay", description: "A test") }
    }

    @Test("With OctoPrint's serial port closed, the recording keeps the preferred profile")
    func preferredProfile() async throws {
        var json: JSONValue = [
            "connector": "octoprint",
            "socket": ["on": [["when": ["auth": "*"], "push": [["history": ["state": ["text": "Offline", "flags": ["closedOrError": true]]]]]]]],
            "http": [
                ["method": "GET", "path": "/api/version", "body": ["server": "2.0.3"]],
                ["method": "GET", "path": "/api/connection", "body": [
                    "current": ["state": "Offline", "printerProfile": .null],
                    "options": ["printerProfiles": [["id": "shed", "name": "Shed Printer"]], "printerProfilePreference": "shed"],
                ]],
                ["method": "POST", "path": "/api/login", "body": ["name": "someone", "session": "secret"]],
            ],
        ]
        json = try await record(try RecordedSession(json: json, name: "closed")).json
        #expect(json["expect"]?["identity"]?["printerModel"]?.stringValue != nil)
        let report = await PrinterConformance.runReadOnly(try RecordedSession(json: json, name: "closed"), make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
        #expect(!String(decoding: try SessionRecorder.fileData(json), as: UTF8.self).lowercased().contains("shed"))
    }

    /// OctoPrint 2.0.3 marks what's sent and received with `>>>` and `<<<`, 1.11.8 with `Send:` and `Recv:`.
    @Test("Console lines of moves, temperatures and acknowledgments stay; words don't")
    func consoleLines() async throws {
        let machine: [JSONValue] = [">>> N12 G1 X10.5 Y2 F600*33", "<<< ok", "Recv: T:21.30/ 0.00 B:21.30/ 0.00 @:64"]
        let words: [JSONValue] = [">>> M117 Hi Alex", "<<< echo:SD card ok wedding.gco"]
        let session: JSONValue = [
            "connector": "octoprint",
            "socket": ["on": [["when": ["auth": "*"], "push": [
                ["current": ["state": ["text": "Operational", "flags": ["operational": true]], "logs": .array(machine + words)]],
            ]]]],
            "http": [
                ["method": "GET", "path": "/api/version", "body": ["server": "2.0.3"]],
                ["method": "POST", "path": "/api/login", "body": ["name": "someone", "session": "secret"]],
            ],
        ]
        let recorded = try await record(try RecordedSession(json: session, name: "console")).json
        let logs = recorded["socket"]?["on"]?[0]?["push"]?[0]?["current"]?["logs"]?.arrayValue
        #expect(logs == machine + [">>> Text removed by the recorder", "<<< Text removed by the recorder"])
    }

    @Test("A print cancelled while recording is cancelled in the recording", arguments: [nil, "Sensor broken in Alex's shed"])
    func cancelledPrint(firmwareError: String?) async throws {
        let job: JSONValue = ["file": ["path": "wedding.gcode"]]
        var cancelling: [String: JSONValue] = ["path": "wedding.gcode", "user": "alexander"]
        cancelling["firmwareError"] = firmwareError.map(JSONValue.string)
        let session: JSONValue = [
            "connector": "octoprint",
            "socket": ["on": [["when": ["auth": "*"], "push": [
                ["history": ["state": ["text": "Printing", "flags": ["operational": true, "printing": true]], "job": job]],
                ["event": ["type": "PrintCancelling", "payload": .object(cancelling)]],
                ["current": ["state": ["text": "Operational", "flags": ["operational": true, "ready": true]], "job": job]],
            ]]]],
            "http": [
                ["method": "GET", "path": "/api/version", "body": ["server": "2.0.3"]],
                ["method": "POST", "path": "/api/login", "body": ["name": "someone", "session": "secret"]],
            ],
        ]
        let recorded = try await record(try RecordedSession(json: session, name: "cancelled")).json
        try expectNothingPersonal(recorded)
        #expect(recorded["expect"]?["snapshot"]?["job"]?["state"] == .string(firmwareError == nil ? "cancelled" : "error"))
        let report = await PrinterConformance.runReadOnly(try RecordedSession(json: recorded, name: "cancelled"), make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
    }

    @Test("A print that's done as its port closes is finished in the recording")
    func finishedPrint() async throws {
        let session: JSONValue = [
            "connector": "octoprint",
            "socket": ["on": [["when": ["auth": "*"], "push": [
                ["history": ["state": ["text": "Printing", "flags": ["operational": true, "printing": true]], "job": ["file": ["path": "wedding.gcode"]]]],
                ["event": ["type": "PrintDone", "payload": ["path": "wedding.gcode", "user": "alexander"]]],
                ["current": ["state": ["text": "Offline", "flags": ["closedOrError": true]], "job": ["file": ["path": .null]]]],
            ]]]],
            "http": [
                ["method": "GET", "path": "/api/version", "body": ["server": "2.0.3"]],
                ["method": "POST", "path": "/api/login", "body": ["name": "someone", "session": "secret"]],
            ],
        ]
        let recorded = try await record(try RecordedSession(json: session, name: "finished")).json
        try expectNothingPersonal(recorded)
        #expect(recorded["expect"]?["snapshot"]?["job"]?["state"] == "complete")
        let report = await PrinterConformance.runReadOnly(try RecordedSession(json: recorded, name: "finished"), make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
    }

    @Test("A message the recorder keeps nothing of leaves no trace")
    func droppedMessages() async throws {
        let session: JSONValue = [
            "connector": "octoprint",
            "socket": ["on": [["when": ["auth": "*"], "push": [
                ["history": ["state": ["text": "Operational", "flags": ["operational": true]]]],
                ["event": ["type": "SomethingNew", "payload": ["secret": "text"]]],
            ]]]],
            "http": [
                ["method": "GET", "path": "/api/version", "body": ["server": "2.0.3"]],
                ["method": "POST", "path": "/api/login", "body": ["name": "someone", "session": "secret"]],
            ],
        ]
        let recorded = try await record(try RecordedSession(json: session, name: "unknown")).json
        let pushes = recorded["socket"]?["on"]?.arrayValue?.flatMap { $0["push"]?.arrayValue ?? [] } ?? []
        #expect(!pushes.isEmpty)
        #expect(pushes.allSatisfy { $0.objectValue?.isEmpty == false })
    }

    @Test("A recording names the commands the host refused")
    func recordsRefusals() async throws {
        let original = try ConformanceTests.refusingSession(jobStatus: 409, refuses: [])
        let json = try await record(original, allowing: .readsAndCommands, commands: Self.kitCommands).json
        #expect(json["expect"]?["refuses"] == ["pause", "resume", "cancel"])
        let report = await PrinterConformance.run(try RecordedSession(json: json, name: "refused"), make: Self.replayed(.octoPrint))
        #expect(report.isPassing, "\(report)")
    }
}

/// Holds up each message from the host.
struct SlowTransport: Transport {
    let delay: Duration
    let transport: any Transport

    func connect(_ request: TransportRequest) async throws -> any TransportConnection {
        Connection(delay: delay, link: try await transport.connect(request))
    }

    private struct Connection: TransportConnection {
        let delay: Duration
        let link: any TransportConnection

        func send(_ text: String) async throws { try await link.send(text) }

        func receive() async throws -> String {
            if delay > .zero { try await Task.sleep(for: delay) }
            return try await link.receive()
        }

        func close() async { await link.close() }
    }
}

/// A host behind a reverse proxy that serves it under a path.
struct PrefixedHost: Transport, HTTPClient {
    let prefix: String
    let replay: ReplayServer

    func connect(_ request: TransportRequest) async throws -> any TransportConnection { try await replay.connect(request) }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        guard request.url.path.hasPrefix(prefix) else { return HTTPResponse(status: 404) }
        var stripped = request
        stripped.url = URL(string: request.url.absoluteString.replacingOccurrences(of: prefix, with: ""))!
        return try await replay.send(stripped)
    }
}
