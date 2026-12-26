// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit
import PrinterKitConformance

/// What real servers answered where the connector expected something else: OctoPrint
/// 2.0.3 and 1.11.8 with the virtual printer, 2026-12-26 (h3ckman/forge-ios#22). The
/// values are cut down to the fields each test needs.
@Suite("OctoPrint: what real servers answer")
struct OctoPrintServerAnswerTests {
    let endpoint = try! PrinterEndpoint("http://octopi.local")

    /// A server that answers `/api/connection` with `connection`, and a new socket with
    /// `history` after the sign-in.
    func server(connection: JSONValue, history: JSONValue = Self.offline) throws -> ReplayServer {
        ReplayServer(session: try RecordedSession(json: [
            "connector": "octoprint",
            "socket": ["on": [["when": ["auth": "user:session"], "push": [["history": history]]]]],
            "http": [
                ["method": "GET", "path": "/api/version", "body": ["api": "0.1", "server": "2.0.3", "text": "OctoPrint 2.0.3"]],
                ["method": "GET", "path": "/api/connection", "body": connection],
                ["method": "POST", "path": "/api/login", "body": ["name": "user", "session": "session"]],
            ],
        ], name: "server"))
    }

    func client(of replay: ReplayServer) -> OctoPrintConnection {
        OctoPrintConnection(
            configuration: .init(endpoint: endpoint, apiKey: "test-key", requestTimeout: .seconds(2), reconnect: .never),
            transport: replay, http: replay
        )
    }

    static let offline: JSONValue = [
        "state": ["text": "Offline", "error": "", "flags": ["operational": false, "error": false, "closedOrError": true]],
        "job": ["file": ["name": .null, "path": .null]], "progress": ["completion": .null], "temps": [], "logs": [],
    ]

    static let operational: JSONValue = [
        "text": "Operational", "error": "", "flags": ["operational": true, "ready": true, "error": false, "closedOrError": false],
    ]

    static let portClosed: JSONValue = [
        "current": ["state": "Closed", "port": .null, "baudrate": .null, "printerProfile": "_default"],
        "options": ["printerProfiles": [["id": "_default", "name": "Default"]], "printerProfilePreference": "_default"],
    ]

    /// Both versions answer a resume sent while they're pausing with 204, and then ignore it.
    @Test("A print is paused once it has paused, not while it's pausing")
    func pausing() {
        let pausing: JSONValue = ["operational": true, "printing": true, "pausing": true, "sdReady": true]
        let paused: JSONValue = ["operational": true, "paused": true, "sdReady": true]
        #expect(OctoPrintConnection.jobState(flags: pausing, completion: 5, hasFile: true) == .printing)
        #expect(OctoPrintConnection.jobState(flags: paused, completion: 5, hasFile: true) == .paused)
    }

    @Test("A chamber the printer doesn't have isn't a heater")
    func noChamber() async throws {
        let connection = client(of: try server(connection: Self.portClosed))
        await connection.apply(current: [
            "state": Self.operational,
            "temps": [["time": 1_798_307_373, "tool0": ["actual": 21.3, "target": 0], "bed": ["actual": 21.3, "target": 0], "chamber": ["actual": .null, "target": .null]]],
        ])
        #expect(await connection.currentSnapshot.heaters.map(\.id) == ["tool0", "bed"])
    }

    @Test("A chamber with a temperature is a heater")
    func chamber() async throws {
        let connection = client(of: try server(connection: Self.portClosed))
        await connection.apply(current: [
            "state": Self.operational,
            "temps": [["tool0": ["actual": 21.3, "target": 0], "chamber": ["actual": 31, "target": .null]]],
        ])
        #expect(await connection.currentSnapshot.heater("chamber")?.actual == 31)
    }

    @Test("Closing the serial port takes the temperatures away")
    func portClosing() async throws {
        let connection = client(of: try server(connection: Self.portClosed))
        await connection.apply(current: ["state": Self.operational, "temps": [["tool0": ["actual": 210, "target": 210]]]])
        var closed = try #require(Self.offline.objectValue)
        closed["temps"] = [["time": 1_798_307_790]]
        await connection.apply(current: .object(closed))
        #expect(await connection.currentSnapshot.heaters.isEmpty)
    }

    @Test("After a firmware error, the state says why")
    func firmwareError() async throws {
        let connection = client(of: try server(connection: Self.portClosed))
        await connection.apply(current: ["state": [
            "text": "Offline after error", "error": "Heating failed, system stopped! Heater_ID: 0",
            "flags": ["operational": false, "error": false, "closedOrError": true],
        ]])
        #expect(await connection.currentSnapshot.firmware
            == .disconnected(message: "Offline after error: Heating failed, system stopped! Heater_ID: 0"))
    }

    @Test("A state that already names its error says it once")
    func errorAlreadyInTheState() async throws {
        let connection = client(of: try server(connection: Self.portClosed))
        await connection.apply(current: ["state": [
            "text": "Error: Heating failed", "error": "Heating failed",
            "flags": ["operational": false, "error": true, "closedOrError": true],
        ]])
        #expect(await connection.currentSnapshot.firmware == .halted(message: "Error: Heating failed"))
    }

    @Test("No error is no message, not an empty one")
    func noError() async throws {
        let connection = client(of: try server(connection: Self.portClosed))
        await connection.apply(current: ["state": Self.operational, "job": ["file": ["path": "cube.gcode"]]])
        let job = try #require(await connection.currentSnapshot.job)
        #expect(job.file == "cube.gcode")
        #expect(job.message == nil)
    }

    @Test("With the serial port closed, the printer's name is its preferred profile's")
    func preferredProfile() async throws {
        let connection = client(of: try server(connection: [
            "current": ["state": "Offline", "port": .null, "baudrate": .null, "printerProfile": .null],
            "options": [
                "printerProfiles": [["id": "_default", "name": "Default"], ["id": "ender", "name": "Ender"]],
                "printerProfilePreference": "ender",
            ],
        ]))
        try await connection.connect()
        #expect(await connection.identity.printerModel == "Ender")
        await connection.disconnect()
    }

    /// The app follows the connection through these events, so a dropped "connected"
    /// leaves it on "Reconnecting…".
    @Test("The console lines a new socket starts with don't push out the connected event")
    func oldConsoleLines() async throws {
        var history = try #require(Self.offline.objectValue)
        history["logs"] = .array((1...300).map { .string("Recv: ok \($0)") })
        let connection = client(of: try server(connection: Self.portClosed, history: .object(history)))
        let events = await connection.events()
        try await connection.connect()
        #expect(await eventually { await connection.currentSnapshot.vendorRaw["state"] != nil })
        await connection.apply(current: ["logs": ["Recv: new"]])

        var sawConnected = false
        var lines: [String] = []
        for await event in events {
            if case .connection(.connected) = event { sawConnected = true }
            if case .console(let line) = event { lines.append(line) }
            if lines.last == "Recv: new" { break }
        }
        #expect(sawConnected)
        #expect(lines == ["Recv: new"])
        await connection.disconnect()
    }

    @Test("A camera without an address isn't a camera")
    func noCamera() async throws {
        let http = ScriptedHTTPClient(["GET /api/settings": [HTTPResponse(status: 200, body: Data("""
        {"webcam": {"webcamEnabled": true, "streamUrl": "", "snapshotUrl": "", "webcams": [
          {"name": "classic", "displayName": "Classic Webcam", "provider": "classicwebcam", "compat": {"stream": "", "snapshot": ""}}
        ]}}
        """.utf8))]])
        let connection = OctoPrintConnection(configuration: .init(endpoint: endpoint, apiKey: "test-key"), transport: try server(connection: Self.portClosed), http: http)
        #expect(try await connection.webcams().isEmpty)
    }

    @Test("Too many key requests is a refusal in the server's words")
    func tooManyKeyRequests() async throws {
        let message = "You have made too many app key requests. Please try again later."
        let http = ScriptedHTTPClient(["POST /plugin/appkeys/request": [HTTPResponse(status: 429, body: try JSONValue.object(["error": .string(message)]).encoded())]])
        await #expect(throws: PrinterError.notAllowed(message)) {
            try await OctoPrintAppKeys(endpoint: endpoint, http: http).authorize(app: "Forge")
        }
    }

    @Test("Too many key requests without the server's words still says what to do", arguments: ["", "<html>Too Many Requests</html>"])
    func tooManyKeyRequestsWithoutWords(body: String) async throws {
        let http = ScriptedHTTPClient(["POST /plugin/appkeys/request": [HTTPResponse(status: 429, body: Data(body.utf8))]])
        await #expect(throws: PrinterError.notAllowed("OctoPrint got too many key requests. Try again in a few minutes.")) {
            try await OctoPrintAppKeys(endpoint: endpoint, http: http).authorize(app: "Forge")
        }
    }
}
