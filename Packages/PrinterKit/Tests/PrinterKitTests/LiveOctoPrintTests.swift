// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
import PrinterKit
import PrinterKitConformance

/// The connector against a running OctoPrint with its virtual printer. Off unless the
/// environment names a server on this machine:
///
/// - `PRINTERKIT_LIVE_OCTOPRINT`: its address, such as `http://127.0.0.1:5000`;
/// - `PRINTERKIT_LIVE_OCTOPRINT_KEY_FILE`: a file holding an administrator's API key;
/// - `PRINTERKIT_LIVE_RECORD_TO` (optional): a folder for the recorded sessions;
/// - `PRINTERKIT_LIVE_RESTART=1` (optional): also waits for you to restart the server.
///
/// These tests upload, heat, move and print. `LiveOctoPrint` refuses any other host, and
/// opens only the virtual printer's port.
@Suite("Live OctoPrint", .serialized, .enabled(if: LiveOctoPrint.isNamed, "PRINTERKIT_LIVE_OCTOPRINT names no server"))
struct LiveOctoPrintTests {
    let server: LiveOctoPrint

    init() throws {
        server = try LiveOctoPrint(environment: ProcessInfo.processInfo.environment)
    }

    // MARK: - Connecting

    @Test("A wrong key is refused")
    func wrongKey() async throws {
        let connection = server.connection(apiKey: "not-the-key")
        do {
            try await connection.connect()
            Issue.record("a wrong key connected")
        } catch PrinterError.unauthorized {}
        #expect(await connection.connectionState == .disconnected)
    }

    @Test("With the serial port closed: disconnected, named, and commands refused")
    func serialPortClosed() async throws {
        try await server.closePort()
        let connection = server.connection()
        try await connection.connect()
        #expect(await eventually(timeout: .seconds(5)) { await connection.currentSnapshot.vendorRaw["state"] != nil })
        let firmware = await connection.currentSnapshot.firmware
        #expect(PrinterConformance.name(of: firmware) == "disconnected")
        #expect(await connection.identity.printerModel == "Default")
        await expectNotAllowed { try await connection.pausePrint() }
        await expectNotAllowed { try await connection.cancelPrint() }
        await connection.disconnect()
    }

    @Test("AppKeys: approved gives a working key, denied throws")
    func appKeys() async throws {
        let appKeys = OctoPrintAppKeys(endpoint: server.endpoint, http: LiveOctoPrint.httpClient)
        #expect(try await appKeys.isAvailable())

        async let granted = appKeys.authorize(app: LiveOctoPrint.appName, timeout: .seconds(20))
        try await server.decideKeyRequest(allow: true)
        let connection = server.connection(apiKey: try await granted)
        try await connection.connect()
        #expect(await connection.connectionState == .connected)
        await connection.disconnect()

        async let denied = appKeys.authorize(app: LiveOctoPrint.appName, timeout: .seconds(20))
        try await server.decideKeyRequest(allow: false)
        do {
            _ = try await denied
            Issue.record("a denied request gave a key")
        } catch PrinterError.denied {}
    }

    @Test("Reconnects after the server restarts",
          .enabled(if: ProcessInfo.processInfo.environment["PRINTERKIT_LIVE_RESTART"] == "1", "PRINTERKIT_LIVE_RESTART isn't 1"))
    func restart() async throws {
        let connection = server.connection(reconnect: ReconnectPolicy(initialDelay: .milliseconds(200), maximumDelay: .seconds(1)))
        try await connection.connect()
        print("Restart the server now.")
        #expect(await eventually(timeout: .seconds(60)) { await connection.connectionState != .connected }, "the server didn't stop")
        #expect(await eventually(timeout: .seconds(60)) { await connection.connectionState == .connected }, "it didn't reconnect")
        _ = try await connection.files()
        await connection.disconnect()
    }

    // MARK: - Idle

    @Test("Temperatures: the heaters the printer has, and their targets")
    func temperatures() async throws {
        try await withVirtualPrinter { connection in
            #expect(await eventually(timeout: .seconds(10)) { await connection.currentSnapshot.heater("tool0")?.actual != nil })
            #expect(await connection.currentSnapshot.heaters.map(\.id) == ["tool0", "bed"])
            try await connection.setTargetTemperature(60, for: "tool0")
            try await connection.setTargetTemperature(40, for: "bed")
            #expect(await eventually(timeout: .seconds(10)) {
                let snapshot = await connection.currentSnapshot
                return snapshot.heater("tool0")?.target == 60 && snapshot.heater("bed")?.target == 40
            })
            try await connection.setTargetTemperature(0, for: "tool0")
            try await connection.setTargetTemperature(0, for: "bed")
            await expectNotAllowed { try await connection.setTargetTemperature(40, for: "chamber") }
        }
    }

    @Test("Home, jog, motors and a console line that's answered")
    func motionAndConsole() async throws {
        try await withVirtualPrinter { connection in
            let events = await connection.events()
            try await connection.home([])
            try await connection.jog(.x, by: 10, speed: 10)
            try await connection.disableMotors()
            try await connection.sendGCode("M115")
            #expect(try await firstLine(containing: "FIRMWARE_NAME", in: events) != nil)
        }
    }

    @Test("Upload without starting, list, delete", arguments: ["pk-live.gcode", "pk Ünï ☃ #1 100% (a+b).gcode"])
    func files(_ name: String) async throws {
        try await withVirtualPrinter { connection in
            let data = Data("G28\n".utf8)
            let result = try await connection.upload(data, filename: name, options: UploadOptions(folder: "pk live"))
            #expect(!result.printStarted)
            #expect(result.file.path == "pk live/" + name)
            let listed = try await connection.files().first { $0.path == result.file.path }
            #expect(listed?.size == data.count)
            #expect(await connection.currentSnapshot.job?.state != .printing)

            try await connection.deleteFile(result.file.path)
            #expect(try await !connection.files().contains { $0.path == result.file.path })
        }
    }

    @Test("No camera set up is no camera")
    func webcams() async throws {
        #expect(try await server.connection().webcams().isEmpty)
    }

    @Test("With nothing printing, pause, resume and cancel are refused")
    func idleJobCommands() async throws {
        try await withVirtualPrinter { connection in
            await expectNotAllowed { try await connection.pausePrint() }
            await expectNotAllowed { try await connection.resumePrint() }
            await expectNotAllowed { try await connection.cancelPrint() }
        }
    }

    // MARK: - Printing

    @Test("Start, pause, resume, cancel")
    func jobControl() async throws {
        try await withVirtualPrinter { connection in
            let log = await PrintLog(following: connection)
            try await startLongPrint(connection)
            #expect(await connection.currentSnapshot.job?.file == Self.longPrint)
            #expect(await eventually(timeout: .seconds(10)) { (await connection.currentSnapshot.progress ?? 0) > 0 })
            await expectNotAllowed { try await connection.jog(.x, by: 1, speed: nil) }

            try await connection.pausePrint()
            #expect(await eventually(timeout: .seconds(10)) { await connection.currentSnapshot.job?.state == .paused })
            try await connection.resumePrint()
            #expect(await eventually(timeout: .seconds(10)) { await connection.currentSnapshot.job?.state == .printing })
            try await connection.cancelPrint()
            #expect(await eventually(timeout: .seconds(10)) { await connection.currentSnapshot.job?.state == .cancelled })
            await expectEvents(in: log, [
                .started(file: Self.longPrint), .paused(file: Self.longPrint, message: nil),
                .resumed(file: Self.longPrint), .cancelled(file: Self.longPrint, message: nil),
            ])
        }
    }

    /// The virtual printer says what it's told to after `!!DEBUG:send`.
    @Test("A firmware error ends the print as failed, in the printer's words", arguments: [false, true])
    func firmwareError(whilePaused: Bool) async throws {
        // The error closes the port, which ends the job too.
        try await withVirtualPrinter(endingJob: false) { connection in
            let log = await PrintLog(following: connection)
            try await startLongPrint(connection)
            if whilePaused {
                try await connection.pausePrint()
                #expect(await eventually(timeout: .seconds(10)) { await connection.currentSnapshot.job?.state == .paused })
            }
            let words = "Heating failed, system stopped! Heater_ID: 0"
            try await connection.sendGCode("!!DEBUG:send Error:" + words)
            #expect(await eventually(timeout: .seconds(20)) { await connection.currentSnapshot.job?.state == .error })

            // OctoPrint adds the printer's next line to the error.
            let message = await connection.currentSnapshot.job?.message
            #expect(message?.hasPrefix(words) == true, "\(message ?? "no message")")
            let paused: [PrintEvent] = whilePaused ? [.paused(file: Self.longPrint, message: nil)] : []
            await expectEvents(in: log, [.started(file: Self.longPrint)] + paused + [.failed(file: Self.longPrint, message: message)])
        }
    }

    @Test("Upload and start: it prints, finishes and is in the history")
    func uploadAndStart() async throws {
        try await withVirtualPrinter { connection in
            let log = await PrintLog(following: connection)
            let name = "pk-live-short.gcode"
            let result = try await connection.upload(Data("G28\nG4 P1500\n".utf8), filename: name, options: UploadOptions(startPrint: true))
            #expect(result.printStarted)
            #expect(await eventually(timeout: .seconds(20)) {
                let job = await connection.currentSnapshot.job
                return job?.file == name && job?.state == .complete
            })
            let time = await connection.currentSnapshot.job?.printingTime
            await expectEvents(in: log, [.started(file: name), .finished(file: name, printingTime: time)])
            #expect(await eventually(timeout: .seconds(5)) {
                (try? await connection.history(limit: 20))?.contains { $0.file == name && $0.state == .complete } == true
            })
            try await connection.deleteFile(name)
        }
    }

    // MARK: - Recording

    /// The sessions the repo keeps: each state with the replies to the kit's commands.
    @Test("Records the sessions",
          .enabled(if: ProcessInfo.processInfo.environment["PRINTERKIT_LIVE_RECORD_TO"] != nil, "PRINTERKIT_LIVE_RECORD_TO names no folder"),
          arguments: RecordedState.allCases)
    func records(_ state: RecordedState) async throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["PRINTERKIT_LIVE_RECORD_TO"]), isDirectory: true)
        try await server.openVirtualPort()
        try await server.endJob()
        if state == .printing {
            try await withVirtualPrinter(endingJob: false) { try await startLongPrint($0) }
        }

        let recorder = try SessionRecorder(
            connector: .octoPrint, endpoint: server.endpoint, allowing: .readsAndCommands,
            transport: LiveOctoPrint.transport, http: LiveOctoPrint.httpClient
        )
        let connection = server.connection(transport: recorder, http: recorder)
        // The kit uploads a file, so the virtual printer has to be the connected one;
        // only then is its port closed for the last state.
        try await server.requireVirtualPort()
        if state == .serialClosed { try await server.closePort() }
        try await connection.connect()
        let version = try await server.version()
        let day = Date.now.formatted(.iso8601.year().month().day())
        let json = try await recorder.session(
            from: connection, watching: .seconds(5),
            source: "OctoPrint \(version) with its virtual printer, recorded by LiveOctoPrintTests on \(day).",
            description: state.summary, commands: SessionRecorderTests.kitCommands
        )
        await connection.disconnect()
        if state != .serialClosed { try await server.endJob() }

        let name = version.replacingOccurrences(of: ".", with: "-") + "-" + state.rawValue
        let report = await PrinterConformance.run(try RecordedSession(json: json, name: name), make: SessionRecorderTests.replayed(.octoPrint))
        try #require(report.isPassing, "\(report)")
        try SessionRecorder.fileData(json).write(to: folder.appendingPathComponent(name + ".json"))
    }

    enum RecordedState: String, CaseIterable, CustomTestStringConvertible {
        case idle, printing
        case serialClosed = "serial-closed"

        var testDescription: String { rawValue }

        var summary: String {
            switch self {
            case .idle: "Connected to the printer, nothing printing."
            case .printing: "A print is running."
            case .serialClosed: "OctoPrint is up, but the printer's serial port isn't connected."
            }
        }
    }

    // MARK: - Helpers

    static let longPrint = "pk live/long.gcode"

    /// Runs `body` with the connector connected to a server whose printer is the virtual
    /// one, and ends whatever it left printing.
    func withVirtualPrinter(endingJob: Bool = true, _ body: (OctoPrintConnection) async throws -> Void) async throws {
        try await server.openVirtualPort()
        try await server.requireVirtualPort()
        let connection = server.connection()
        try await connection.connect()
        // The first push has arrived too, so what `body` sees next is new.
        #expect(await eventually(timeout: .seconds(10)) {
            let snapshot = await connection.currentSnapshot
            return snapshot.firmware == .ready && snapshot.vendorRaw["state"] != nil
        })
        var failure: (any Error)?
        do { try await body(connection) } catch { failure = error }
        await connection.disconnect()
        if endingJob { try await server.endJob() }
        if let failure { throw failure }
    }

    /// Starts a print of a few minutes of short waits; whoever starts it cancels it.
    func startLongPrint(_ connection: OctoPrintConnection) async throws {
        let moves = (0..<400).map { "G1 X\($0 % 50) Y\($0 % 40) F600\nG4 P400\n" }.joined()
        let result = try await connection.upload(Data(("G28\n" + moves).utf8), filename: "long.gcode", options: UploadOptions(folder: "pk live"))
        try await connection.startPrint(result.file.path)
        #expect(await eventually(timeout: .seconds(10)) { await connection.currentSnapshot.job?.state == .printing })
    }

    /// The print events of a connection, as the app gets them: from every snapshot in order.
    actor PrintLog {
        private(set) var events: [PrintEvent] = []
        private var detector = PrintEventDetector()

        init(following connection: OctoPrintConnection) async {
            let snapshots = await connection.snapshots()
            Task { [weak self] in
                for await snapshot in snapshots { await self?.receive(snapshot) }
            }
        }

        private func receive(_ snapshot: PrinterSnapshot) { events += detector.receive(snapshot) }
    }

    /// `expected` and nothing more, also after a few more pushes.
    func expectEvents(in log: PrintLog, _ expected: [PrintEvent], sourceLocation: SourceLocation = #_sourceLocation) async {
        _ = await eventually(timeout: .seconds(5)) { await log.events.count >= expected.count }
        try? await Task.sleep(for: .seconds(2))
        #expect(await log.events == expected, sourceLocation: sourceLocation)
    }

    func expectNotAllowed(_ command: () async throws -> Void, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            try await command()
            Issue.record("the host accepted it", sourceLocation: sourceLocation)
        } catch PrinterError.notAllowed {
        } catch {
            Issue.record("it threw \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The first console line holding `text`, or nil after 10 seconds.
    func firstLine(containing text: String, in events: AsyncStream<PrinterEvent>) async throws -> String? {
        try await withThrowingTaskGroup(of: String?.self) { group in
            group.addTask {
                for await event in events {
                    if case .console(let line) = event, line.contains(text) { return line }
                }
                return nil
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                return nil
            }
            defer { group.cancelAll() }
            return try await group.next() ?? nil
        }
    }
}

/// The server the live tests run against, and what only they do to it: opening and
/// closing the virtual printer's port, and answering a key request.
struct LiveOctoPrint {
    static let isNamed = ProcessInfo.processInfo.environment["PRINTERKIT_LIVE_OCTOPRINT"] != nil
    /// The virtual printer's port. No other port is ever opened.
    static let port = "VIRTUAL"
    static let notVirtual = "The server is connected to a printer that isn't the virtual one, so the live tests leave it alone"

    /// The app the tests ask for a key as.
    static let appName = "PrinterKit tests"

    /// Follows no redirect: one could take a command and the key to another host.
    private static let session = URLSession(configuration: .ephemeral, delegate: RedirectRefusal(), delegateQueue: nil)
    static let httpClient = URLSessionHTTPClient(session: session)
    static let transport = URLSessionWebSocketTransport(session: session)

    private final class RedirectRefusal: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    let endpoint: PrinterEndpoint
    private let apiKey: String
    private let http: any HTTPClient

    /// Throws for a host that isn't this machine: these tests move a printer.
    init(environment: [String: String], http: any HTTPClient = LiveOctoPrint.httpClient) throws {
        self.http = http
        guard let address = environment["PRINTERKIT_LIVE_OCTOPRINT"], let keyFile = environment["PRINTERKIT_LIVE_OCTOPRINT_KEY_FILE"] else {
            throw PrinterError.unauthorized("The live tests need PRINTERKIT_LIVE_OCTOPRINT and PRINTERKIT_LIVE_OCTOPRINT_KEY_FILE")
        }
        endpoint = try PrinterEndpoint(address)
        guard Self.isThisMachine(endpoint) else {
            throw PrinterError.notAllowed("The live tests move the printer, so they only run against 127.0.0.1")
        }
        apiKey = try String(contentsOfFile: keyFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isThisMachine(_ endpoint: PrinterEndpoint) -> Bool { endpoint.baseURL.host == "127.0.0.1" }

    func connection(
        apiKey: String? = nil, transport: any Transport = LiveOctoPrint.transport,
        http: any HTTPClient = LiveOctoPrint.httpClient, reconnect: ReconnectPolicy = .never
    ) -> OctoPrintConnection {
        OctoPrintConnection(
            configuration: .init(endpoint: endpoint, apiKey: apiKey ?? self.apiKey, reconnect: reconnect),
            transport: transport, http: http
        )
    }

    func version() async throws -> String {
        try #require(try await send("GET", "/api/version")?["server"]?.stringValue)
    }

    // MARK: The serial port

    /// True only when the server says its port is closed, false when the virtual printer has
    /// it. Throws for anything else: opening or closing the port could cut off a real print.
    private func portIsFree() async throws -> Bool {
        let current = try await send("GET", "/api/connection")?["current"]
        if let port = current?["port"]?.stringValue {
            guard port == Self.port else { throw PrinterError.notAllowed(Self.notVirtual) }
            return false
        }
        let state = current?["state"]?.stringValue ?? ""
        guard state == "Closed" || state.hasPrefix("Offline") else { throw PrinterError.notAllowed(Self.notVirtual) }
        return true
    }

    func openVirtualPort() async throws {
        guard try await portIsFree() else { return }
        try await send("POST", "/api/connection", [
            "command": "connect", "port": .string(Self.port), "baudrate": 115_200, "autoconnect": false, "save": false,
        ])
        try #require(await eventually(timeout: .seconds(20)) {
            (try? await send("GET", "/api/printer"))?["state"]?["flags"]?["operational"] == true
        }, "the virtual printer didn't connect")
    }

    /// Call before anything that uploads, heats, moves or prints.
    func requireVirtualPort() async throws {
        let isFree = try await portIsFree()
        try #require(!isFree, "the virtual printer isn't connected")
    }

    func closePort() async throws {
        if try await portIsFree() { return }
        try await send("POST", "/api/connection", ["command": "disconnect"])
        try #require(await eventually(timeout: .seconds(10)) {
            (try? await portIsFree()) == true
        }, "the port didn't close")
    }

    /// Cancels the print, if there is one, and waits until it's over.
    func endJob() async throws {
        try await requireVirtualPort()
        guard try await !isIdle() else { return }
        try await send("POST", "/api/job", ["command": "cancel"])
        try #require(await eventually(timeout: .seconds(20)) { (try? await isIdle()) == true }, "the print didn't end")
    }

    private func isIdle() async throws -> Bool {
        try await send("GET", "/api/printer")?["state"]?["flags"]?["ready"] == true
    }

    // MARK: AppKeys

    /// Answers the tests' own key request, as a person does in OctoPrint's web interface.
    /// Someone else's stays waiting.
    func decideKeyRequest(allow: Bool) async throws {
        var token: String?
        for _ in 0..<50 {
            token = try await send("GET", "/api/plugin/appkeys")?["pending"]?.objectValue?
                .first { $0.value["app_id"]?.stringValue == Self.appName }?.key
            if token != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let waiting = try #require(token, "no key request is waiting")
        try await send("POST", "/plugin/appkeys/decision/" + waiting, ["decision": .bool(allow)])
    }

    // MARK: REST

    @discardableResult
    private func send(_ method: String, _ path: String, _ json: JSONValue? = nil) async throws -> JSONValue? {
        var headers = ["X-Api-Key": apiKey]
        if json != nil { headers["Content-Type"] = "application/json" }
        let response = try await http.send(HTTPRequest(
            method: method, url: endpoint.httpURL(path: path), headers: headers, body: try json?.encoded() ?? Data()
        ))
        guard (200..<300).contains(response.status) else {
            throw PrinterError.http(status: response.status, message: "\(method) \(path)")
        }
        return response.body.isEmpty ? nil : try JSONValue(parsing: response.body)
    }
}

/// Runs everywhere: the live tests' own guard.
@Suite("Live OctoPrint guard")
struct LiveOctoPrintGuardTests {
    @Test("Only this machine", arguments: [
        ("http://127.0.0.1:5210", true), ("http://octopi.local", false), ("http://192.0.2.10", false),
        ("http://127.0.0.1.example.com", false), ("http://localhost.example.com", false),
    ])
    func onlyThisMachine(address: String, allowed: Bool) throws {
        if allowed {
            #expect(throws: Never.self) { try Self.liveServer(address: address) }
        } else {
            #expect(throws: PrinterError.self) { try Self.liveServer(address: address) }
        }
    }

    @Test("A printer that isn't the virtual one keeps its port", arguments: [
        #"{"port": "/dev/ttyUSB0", "state": "Printing"}"#,
        #"{"port": "/dev/ttyUSB0", "state": "Closed"}"#,
        #"{"port": null, "state": "Printing"}"#,
        #"{"port": null, "state": "Operational"}"#,
        #"{"port": null}"#,
        "{}",
    ])
    func realPrinterKeepsItsPort(current: String) async throws {
        let http = Self.server(connection: current)
        let server = try Self.liveServer(http)
        await #expect(throws: PrinterError.notAllowed(LiveOctoPrint.notVirtual)) { try await server.closePort() }
        await #expect(throws: PrinterError.notAllowed(LiveOctoPrint.notVirtual)) { try await server.openVirtualPort() }
        #expect(await http.requests.allSatisfy { $0.method == "GET" }, "the server was told to change its port")
    }

    /// 2.0.3 calls a closed port "Offline" and 1.11.8 "Closed".
    @Test("A closed port is free", arguments: ["Closed", "Offline", "Offline after error"])
    func closedPortIsFree(state: String) async throws {
        let http = Self.server(connection: #"{"port": null, "state": "\#(state)"}"#)
        try await Self.liveServer(http).closePort()
        #expect(await http.requests.map(\.method) == ["GET"])
    }

    @Test("Only the tests' own key request is answered")
    func ownKeyRequest() async throws {
        let http = ScriptedHTTPClient([
            "GET /api/plugin/appkeys": [HTTPResponse(status: 200, body: Data("""
            {"keys": [], "pending": {
              "a": {"app_id": "Someone's app"}, "b": {"app_id": "PrinterKit tests"},
              "c": {"app_id": "Another app"}, "d": {"app_id": "PrinterKit tests 2"}
            }}
            """.utf8))],
            "POST /plugin/appkeys/decision/b": [HTTPResponse(status: 204)],
        ])
        try await Self.liveServer(http).decideKeyRequest(allow: true)
        #expect(await http.requests.map(\.url.path) == ["/api/plugin/appkeys", "/plugin/appkeys/decision/b"])
    }

    #if canImport(Network)
    @Test("A redirect isn't followed: a command and the key stay with the server")
    func redirect() async throws {
        let other = FixedAnswerHost(), redirecting = FixedAnswerHost()
        let elsewhere = try await other.start(answering: "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}")
        let address = try await redirecting.start(
            answering: "HTTP/1.1 307 Temporary Redirect\r\nLocation: \(elsewhere)/api/job\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        )
        let server = try Self.liveServer(address: address)
        await #expect(throws: PrinterError.self) { try await server.version() }
        await #expect(throws: PrinterError.self) { try await server.connection().pausePrint() }
        #expect(await redirecting.requests.count == 2)
        #expect(await other.requests.isEmpty, "the redirect was followed")
        await other.stop()
        await redirecting.stop()
    }
    #endif

    /// Answers `/api/connection` with `current`.
    static func server(connection current: String) -> ScriptedHTTPClient {
        ScriptedHTTPClient(["GET /api/connection": [HTTPResponse(status: 200, body: Data(#"{"current": \#(current)}"#.utf8))]])
    }

    static func liveServer(_ http: ScriptedHTTPClient) throws -> LiveOctoPrint {
        try withEnvironment(address: "http://127.0.0.1:5210") { try LiveOctoPrint(environment: $0, http: http) }
    }

    /// With the HTTP client the live tests use.
    static func liveServer(address: String) throws -> LiveOctoPrint {
        try withEnvironment(address: address) { try LiveOctoPrint(environment: $0) }
    }

    /// The environment that names the server, with a key file that's gone afterwards.
    static func withEnvironment<Result>(address: String, _ body: ([String: String]) throws -> Result) throws -> Result {
        let keyFile = FileManager.default.temporaryDirectory.appendingPathComponent("pk-live-\(UUID().uuidString)")
        try Data("key\n".utf8).write(to: keyFile)
        defer { try? FileManager.default.removeItem(at: keyFile) }
        return try body(["PRINTERKIT_LIVE_OCTOPRINT": address, "PRINTERKIT_LIVE_OCTOPRINT_KEY_FILE": keyFile.path])
    }
}
