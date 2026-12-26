// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit
import PrinterKitConformance

/// Answers HTTP by path with a queue of responses per path (the last one repeats).
actor ScriptedHTTPClient: HTTPClient {
    private var script: [String: [HTTPResponse]]
    private(set) var requests: [HTTPRequest] = []

    init(_ script: [String: [HTTPResponse]]) {
        self.script = script
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        let key = "\(request.method) \(request.url.path)"
        guard var queue = script[key], !queue.isEmpty else { return HTTPResponse(status: 404) }
        let response = queue.count > 1 ? queue.removeFirst() : queue[0]
        script[key] = queue
        return response
    }
}

@Suite("OctoPrint")
struct OctoPrintTests {
    let endpoint = try! PrinterEndpoint("http://octopi.local")

    func connected(_ name: String = "2-0-3-printing") async throws -> (OctoPrintConnection, ReplayServer) {
        let session = try ConformanceTests.session("octoprint", name)
        let replay = ReplayServer(session: session)
        let connection = OctoPrintConnection(
            configuration: .init(endpoint: endpoint, apiKey: "test-key", requestTimeout: .seconds(2), reconnect: PrinterConformance.fastReconnect),
            transport: replay, http: replay
        )
        try await connection.connect()
        return (connection, replay)
    }

    func httpRequests(_ replay: ReplayServer) async -> [HTTPRequest] {
        await replay.traffic.compactMap { if case .http(let request) = $0 { request } else { nil } }
    }

    @Test("Connect reads the version and profile, logs in passively, then authenticates the socket")
    func connect() async throws {
        let (connection, replay) = try await connected()
        let traffic = await replay.traffic
        let http = await httpRequests(replay)
        #expect(http.map { "\($0.method) \($0.url.path)" } == ["GET /api/version", "GET /api/connection", "POST /api/login"])
        #expect(http.allSatisfy { $0.headers["X-Api-Key"] == "test-key" })
        #expect(try JSONValue(parsing: http[2].body) == ["passive": true])

        guard case .open(let open) = traffic[3] else { Issue.record("expected the socket next"); return }
        #expect(open.url.absoluteString == "ws://octopi.local/sockjs/websocket")
        let frames = traffic.compactMap { if case .frame(let text) = $0 { try? JSONValue(parsing: Data(text.utf8)) } else { nil } }
        #expect(frames.first?["subscribe"]?["state"]?["logs"] == true)
        #expect(frames.dropFirst().first == ["auth": "user1:session1"])

        #expect(await eventually { await connection.currentSnapshot.progress == 0.03395585738539898 })
        await connection.disconnect()
    }

    @Test("A wrong API key fails connect with unauthorized")
    func wrongKey() async throws {
        let http = ScriptedHTTPClient(["GET /api/version": [HTTPResponse(status: 403, body: Data(#"{"error":"Forbidden"}"#.utf8))]])
        let connection = OctoPrintConnection(configuration: .init(endpoint: endpoint, apiKey: "nope"), transport: MockTransport(server: try MockMoonraker()), http: http)
        await #expect(throws: PrinterError.unauthorized("Forbidden")) { try await connection.connect() }
        #expect(await connection.connectionState == .disconnected)
    }

    @Test("Commands use OctoPrint's REST shapes (replay only)")
    func commands() async throws {
        let (connection, replay) = try await connected("by-hand")
        let before = await httpRequests(replay).count

        try await connection.setTargetTemperature(215.4, for: "tool0")
        try await connection.setTargetTemperature(60, for: "bed")
        try await connection.setTargetTemperature(40, for: "chamber")
        try await connection.home([])
        try await connection.jog(.z, by: 0.1, speed: 10)
        try await connection.startPrint("parts/my bracket.gcode")
        try await connection.pausePrint()
        try await connection.resumePrint()
        try await connection.cancelPrint()
        try await connection.sendGCode("M117 hi\n\n  M118 there ")
        try await connection.deleteFile("old.gcode")
        await #expect(throws: PrinterError.self) { try await connection.setTargetTemperature(50, for: "dryer") }

        let sent = await httpRequests(replay).dropFirst(before)
        let lines = try sent.map { "\($0.method) \($0.url.absoluteString) " + ($0.body.isEmpty ? "" : String(decoding: try JSONValue(parsing: $0.body).encoded(), as: UTF8.self)) }
        #expect(lines == [
            #"POST http://octopi.local/api/printer/tool {"command":"target","targets":{"tool0":215}}"#,
            #"POST http://octopi.local/api/printer/bed {"command":"target","target":60}"#,
            #"POST http://octopi.local/api/printer/chamber {"command":"target","target":40}"#,
            #"POST http://octopi.local/api/printer/printhead {"axes":["x","y","z"],"command":"home"}"#,
            #"POST http://octopi.local/api/printer/printhead {"command":"jog","speed":600,"z":0.1}"#,
            #"POST http://octopi.local/api/files/local/parts/my%20bracket.gcode {"command":"select","print":true}"#,
            #"POST http://octopi.local/api/job {"action":"pause","command":"pause"}"#,
            #"POST http://octopi.local/api/job {"action":"resume","command":"pause"}"#,
            #"POST http://octopi.local/api/job {"command":"cancel"}"#,
            #"POST http://octopi.local/api/printer/command {"commands":["M117 hi","M118 there"]}"#,
            "DELETE http://octopi.local/api/files/local/old.gcode ",
        ])
        await connection.disconnect()
    }

    @Test("Upload is a multipart POST; print=true only when asked")
    func upload() async throws {
        let (connection, replay) = try await connected()
        let result = try await connection.upload(Data("G28\n".utf8), filename: "cube.gcode", options: UploadOptions(folder: "forge", startPrint: true))
        #expect(result.file.path == "conformance.gcode")  // what the recording answers
        #expect(result.file.location == "local")
        let request = try #require(await httpRequests(replay).last)
        #expect(request.url.absoluteString == "http://octopi.local/api/files/local")
        let body = String(decoding: request.body, as: UTF8.self)
        #expect(body.contains("name=\"path\"\r\n\r\nforge\r\n"))
        #expect(body.contains("name=\"print\"\r\n\r\ntrue\r\n"))
        #expect(body.contains("filename=\"cube.gcode\""))
        await connection.disconnect()
    }

    @Test("Files flatten folders; history comes from each file's last print; webcams from settings")
    func reads() async throws {
        let (connection, _) = try await connected("by-hand")
        let files = try await connection.files()
        #expect(files.map(\.path) == ["file1.gcode", "folder1/file2.gcode"])
        #expect(files[1].size == 2_500_000)

        let history = try await connection.history(limit: 5)
        #expect(history == [JobRecord(id: "file1.gcode", file: "file1.gcode", state: .complete, ended: Date(timeIntervalSince1970: 1733790000), printingTime: 3550.2)])

        let cams = try await connection.webcams()
        #expect(cams.count == 1)
        #expect(cams.first?.streamURL?.absoluteString == "http://octopi.local/webcam/?action=stream")
        #expect(cams.first?.snapshotURL?.absoluteString == "http://127.0.0.1:8080/?action=snapshot")
        #expect(cams.first?.flipVertical == true)
        #expect(await eventually { await connection.identity.firmware == "Marlin 2.1.2.4" })
        await connection.disconnect()
    }

    @Test("OctoPrint before 1.9 has a single camera, without a list")
    func singleCamera() async throws {
        let http = ScriptedHTTPClient(["GET /api/settings": [HTTPResponse(status: 200, body: Data("""
        {"webcam": {"webcamEnabled": true, "streamUrl": "/webcam/?action=stream", "snapshotUrl": "http://127.0.0.1:8080/?action=snapshot",
          "flipH": false, "flipV": true, "rotate90": true, "streamRatio": "16:9"}}
        """.utf8))]])
        let connection = OctoPrintConnection(configuration: .init(endpoint: endpoint, apiKey: "test-key"), http: http)
        #expect(try await connection.webcams() == [Webcam(
            name: "webcam",
            streamURL: URL(string: "http://octopi.local/webcam/?action=stream"),
            snapshotURL: URL(string: "http://127.0.0.1:8080/?action=snapshot"),
            flipVertical: true, rotation: 270, aspectRatio: "16:9"
        )])
    }

    @Test("Pushes map to the neutral snapshot, events and console lines")
    func pushes() async throws {
        let (connection, _) = try await connected()
        let events = await connection.events()
        // The recording's last push has arrived.
        #expect(await eventually { await connection.currentSnapshot.progress == 0.03395585738539898 })
        #expect(await connection.currentSnapshot.job?.file == "file1.gcode")

        await connection.apply(current: [
            "state": ["text": "Printing", "flags": ["operational": true, "printing": true]],
            "job": ["file": ["name": "file1.gcode", "path": "file1.gcode"]],
            "progress": ["completion": 25, "printTimeLeft": 480], "currentZ": 0.8,
        ])
        #expect(await connection.currentSnapshot.job?.timeLeft == 480)
        #expect(await connection.currentSnapshot.vendorRaw["currentZ"] == 0.8)

        // A pause, then an error from the firmware.
        await connection.apply(current: ["state": ["text": "Paused", "flags": ["operational": true, "paused": true]], "logs": ["Recv: // action:paused"]])
        #expect(await connection.currentSnapshot.job?.state == .paused)
        await connection.apply(current: ["state": ["text": "Error: Heating failed", "flags": ["operational": false, "error": true, "closedOrError": true]]])
        #expect(await connection.currentSnapshot.firmware == .halted(message: "Error: Heating failed"))
        // Pushes without temperatures keep the last readings.
        #expect(await connection.currentSnapshot.heater("tool0")?.actual == 21.64)

        var seen: [PrinterEvent] = []
        for await event in events {
            if case .console = event { seen.append(event) }
            if case .firmware = event { seen.append(event); break }
        }
        // (The recorded session's own log lines may come first.)
        #expect(Array(seen.suffix(2)) == [.console("Recv: // action:paused"), .firmware(.halted(message: "Error: Heating failed"))])
        await connection.disconnect()
    }

    @Test("State mapping", arguments: [
        ("Operational", ["operational": true], FirmwareState.ready),
        ("Offline", ["closedOrError": true], FirmwareState.disconnected(message: "Offline")),
        ("Connecting", [:], FirmwareState.starting(message: "Connecting")),
        ("Offline after error", ["closedOrError": true, "error": true], FirmwareState.halted(message: "Offline after error")),
    ] as [(String, JSONValue, FirmwareState)])
    func firmwareStates(text: String, flags: JSONValue, expected: FirmwareState) {
        #expect(OctoPrintConnection.firmwareState(text: text, flags: flags) == expected)
    }

    @Test("Frames: plain JSON, and SockJS framing too")
    func frames() {
        #expect(OctoPrintConnection.messages(in: #"{"current":{"a":1}}"#) == [["current": ["a": 1]]])
        #expect(OctoPrintConnection.messages(in: #"a["{\"event\":{\"type\":\"X\"}}"]"#) == [["event": ["type": "X"]]])
        #expect(OctoPrintConnection.messages(in: "o").isEmpty)
        #expect(OctoPrintConnection.messages(in: "h").isEmpty)
    }

    @Test("AppKeys: request, wait while pending, get the key")
    func appKeysGranted() async throws {
        let http = ScriptedHTTPClient([
            "GET /plugin/appkeys/probe": [HTTPResponse(status: 204)],
            "POST /plugin/appkeys/request": [HTTPResponse(status: 201, headers: ["Location": "/plugin/appkeys/request/tok"], body: Data(#"{"app_token":"tok"}"#.utf8))],
            "GET /plugin/appkeys/request/tok": [HTTPResponse(status: 202), HTTPResponse(status: 202), HTTPResponse(status: 200, body: Data(#"{"api_key":"granted-key"}"#.utf8))],
        ])
        let appKeys = OctoPrintAppKeys(endpoint: endpoint, http: http)
        #expect(try await appKeys.isAvailable())
        let key = try await appKeys.authorize(app: "Forge", user: "alex", pollInterval: .milliseconds(5))
        #expect(key == "granted-key")
        let request = try #require(await http.requests.first { $0.url.path == "/plugin/appkeys/request" })
        #expect(try JSONValue(parsing: request.body) == ["app": "Forge", "user": "alex"])
        #expect(await http.requests.filter { $0.url.path == "/plugin/appkeys/request/tok" }.count == 3)
        #expect(await http.requests.allSatisfy { $0.headers["X-Api-Key"] == nil })
    }

    @Test("AppKeys: denied, or missing plugin")
    func appKeysDenied() async throws {
        let http = ScriptedHTTPClient([
            "GET /plugin/appkeys/probe": [HTTPResponse(status: 404)],
            "POST /plugin/appkeys/request": [HTTPResponse(status: 201, body: Data(#"{"app_token":"tok"}"#.utf8))],
            "GET /plugin/appkeys/request/tok": [HTTPResponse(status: 202), HTTPResponse(status: 404)],
        ])
        let appKeys = OctoPrintAppKeys(endpoint: endpoint, http: http)
        #expect(try await appKeys.isAvailable() == false)
        // Something that isn't OctoPrint (a web server's 405 page) isn't available either.
        let nginx = ScriptedHTTPClient(["GET /plugin/appkeys/probe": [HTTPResponse(status: 405, body: Data("<html><title>405 Not Allowed</title></html>".utf8))]])
        #expect(try await OctoPrintAppKeys(endpoint: endpoint, http: nginx).isAvailable() == false)
        #expect(PrinterError.fromHTTP(status: 500, message: OctoPrintConnection.errorMessage(from: Data("<html>oops</html>".utf8))).localizedDescription == "The host answered HTTP 500.")
        await #expect(throws: PrinterError.self) { try await appKeys.authorize(app: "Forge", pollInterval: .milliseconds(5)) }
    }
}
