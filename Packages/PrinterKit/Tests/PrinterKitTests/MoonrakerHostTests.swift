// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit

/// Everything here runs against `MockMoonraker`; no request leaves the process.
@Suite("MoonrakerHost")
struct MoonrakerHostTests {
    @Test("Connect identifies with client info and API key, then subscribes")
    func identify() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        #expect(await host.connectionState == .connected(connectionID: 1730367696))
        #expect(await host.connectionID == 1730367696)

        let request = try #require(await server.requests.first)
        #expect(request.url.absoluteString == "ws://printer.local:7125/websocket")
        #expect(request.headers["X-Api-Key"] == "test-api-key")

        #expect(await server.sentMethods == ["server.connection.identify", "server.info", "printer.objects.subscribe"])

        let identify = try #require(await server.sent.first)
        #expect(identify["jsonrpc"] == "2.0")
        #expect(identify["id"]?.intValue != nil)
        let params = try #require(identify["params"])
        #expect(params["client_name"] == "Forge")
        #expect(params["version"] == "0.0.1")
        #expect(params["type"] == "mobile")
        #expect(params["url"] == "https://example.invalid/forge")
        #expect(params["api_key"] == "test-api-key")

        let subscribe = try #require(await server.sent("printer.objects.subscribe").first)
        let objects = try #require(subscribe["params"]?["objects"]?.objectValue)
        for name in ["webhooks", "print_stats", "virtual_sdcard", "display_status", "toolhead", "extruder", "heater_bed", "fan"] {
            #expect(objects[name] == .null, "subscribes to all of \(name)")
        }

        await host.disconnect()
        #expect(await host.connectionState == .disconnected)
    }

    @Test("Without an API key, nothing key-related is sent")
    func identifyWithoutKey() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server, apiKey: nil)
        try await host.connect()
        #expect(await server.requests.first?.headers["X-Api-Key"] == nil)
        #expect(await server.sent.first?["params"]?["api_key"] == nil)
        await host.disconnect()
    }

    @Test("The subscribe snapshot, then partial updates, merge into one state")
    func subscribeMergesPartialUpdates() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        let snapshot = await host.currentState
        #expect(snapshot.print.state == .printing)
        #expect(snapshot.print.filename == "cube.gcode")
        #expect(snapshot.extruder.temperature == 209.8)
        #expect(snapshot.extruder.target == 210)
        #expect(snapshot.toolhead.homedAxes == [.x, .y, .z])
        #expect(snapshot.print.currentLayer == 3)
        #expect(snapshot.fan.rpm == nil)

        let states = await host.states()
        await server.push(try fixture("status_update_temps"))
        await server.push(try fixture("status_update_progress"))

        var last: PrinterState?
        for await state in states {
            last = state
            if state.eventTime == 578245.3301 { break }
        }
        let merged = try #require(last)

        // Changed fields took the new values…
        #expect(merged.extruder.temperature == 210.4)
        #expect(merged.heaterBed.temperature == 60.1)
        #expect(merged.heaterBed.power == 0.25)
        #expect(merged.virtualSDCard.progress == 0.25)
        #expect(merged.virtualSDCard.filePosition == 25000)
        #expect(merged.print.printDuration == 160)
        #expect(merged.print.currentLayer == 4)
        #expect(merged.toolhead.position == Position(x: 101.5, y: 109, z: 0.8, e: 1210))
        // …and everything else kept the last value, nested objects included.
        #expect(merged.extruder.target == 210)
        #expect(merged.extruder.pressureAdvance == 0.05)
        #expect(merged.heaterBed.target == 60)
        #expect(merged.print.filename == "cube.gcode")
        #expect(merged.print.totalLayers == 50)
        #expect(merged.virtualSDCard.fileSize == 100000)
        #expect(merged.toolhead.homedAxes == [.x, .y, .z])
        #expect(merged.klippy.state == .ready)
        #expect(merged.gcodeMove.speedFactor == 1)
        #expect(merged.eventTime == 578245.3301)

        await host.disconnect()
    }

    @Test("JSON-RPC errors map to typed errors")
    func requestError() async throws {
        let server = try MockMoonraker()
        await server.setReply("server.files.list", .error(code: 400, message: "Invalid root"))
        await server.setReply("server.webcams.list", .error(code: -32601, message: "Method not found"))
        await server.setReply("printer.info", .error(code: 401, message: "Unauthorized"))
        let host = try makeHost(server: server)
        try await host.connect()

        await #expect(throws: PrinterError.rpc(code: 400, message: "Invalid root")) {
            try await host.files(root: "nope")
        }
        do {
            _ = try await host.webcams()
            Issue.record("expected an error")
        } catch let error as PrinterError {
            #expect(error.isMethodNotFound)
        }
        await #expect(throws: PrinterError.unauthorized("Unauthorized")) {
            try await host.printerInfo()
        }
        // The connection survives errors.
        #expect(await host.connectionState == .connected(connectionID: 1730367696))
        await host.disconnect()
    }

    @Test("A request with no reply times out")
    func timeout() async throws {
        let server = try MockMoonraker()
        await server.setReply("printer.info", .silence)
        let host = try makeHost(server: server, requestTimeout: .milliseconds(150))
        try await host.connect()

        let clock = ContinuousClock()
        let start = clock.now
        await #expect(throws: PrinterError.timeout(method: "printer.info")) {
            try await host.printerInfo()
        }
        #expect(clock.now - start < .seconds(2))
        // Later requests still work.
        #expect(try await host.serverInfo().apiVersion == [1, 5, 0])
        await host.disconnect()
    }

    @Test("A dropped connection reconnects with backoff, identifies, and resubscribes")
    func reconnect() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        let events = await host.events()
        try await host.connect()

        // A request in flight when the socket drops fails cleanly.
        await server.setReply("printer.info", .silence)
        let inFlight = Task { try await host.printerInfo() }
        #expect(await eventually { await server.sent("printer.info").count == 1 })

        await server.setFailNextConnects(1)  // first retry fails, second succeeds
        await server.dropCurrent()

        await #expect(throws: PrinterError.connectionClosed) { try await inFlight.value }
        #expect(await eventually { await server.connectCount == 3 })
        #expect(await eventually { if case .connected = await host.connectionState { true } else { false } })

        #expect(await server.sent("server.connection.identify").count == 2)
        #expect(await server.sent("printer.objects.subscribe").count == 2)

        var seen: [ConnectionState] = []
        for await event in events {
            guard case .connection(let state) = event else { continue }
            seen.append(state)
            if seen.filter({ if case .connected = $0 { true } else { false } }).count == 2 { break }
        }
        #expect(seen.first == .connecting)
        #expect(seen.contains(.reconnecting(attempt: 1, delay: .milliseconds(10))))
        #expect(seen.contains(.reconnecting(attempt: 2, delay: .milliseconds(20))))

        // Updates on the new socket still land.
        await server.push(try fixture("status_update_temps"))
        #expect(await eventually { await host.currentState.extruder.temperature == 210.4 })
        await host.disconnect()
    }

    @Test("Reconnecting gives up after the policy's attempts")
    func reconnectGivesUp() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server, reconnect: ReconnectPolicy(initialDelay: .milliseconds(5), maximumAttempts: 2))
        try await host.connect()
        await server.setFailNextConnects(10)
        await server.dropCurrent()
        #expect(await eventually { await host.connectionState == .failed(.connectionClosed) })
        #expect(await server.connectCount == 3)
        await #expect(throws: PrinterError.notConnected) { try await host.serverInfo() }
    }

    @Test("Disconnect stops reconnecting")
    func disconnectStopsReconnecting() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server, reconnect: ReconnectPolicy(initialDelay: .milliseconds(200)))
        try await host.connect()
        await server.dropCurrent()
        #expect(await eventually { if case .reconnecting = await host.connectionState { true } else { false } })
        await host.disconnect()
        try await Task.sleep(for: .milliseconds(300))
        #expect(await server.connectCount == 1)
        #expect(await host.connectionState == .disconnected)
    }

    @Test("A failed first connect throws and doesn't retry")
    func connectFailure() async throws {
        let server = try MockMoonraker()
        await server.setFailNextConnects(1)
        let host = try makeHost(server: server)
        await #expect(throws: PrinterError.transport("connection refused (mock)")) { try await host.connect() }
        #expect(await host.connectionState == .disconnected)
        try await host.connect()
        #expect(await server.connectCount == 2)
        await host.disconnect()
    }

    @Test("If Klippy isn't ready, the subscription waits for notify_klippy_ready")
    func klippyReadyLater() async throws {
        let server = try MockMoonraker()
        await server.setReply("server.info", .result(try fixture("server_info_startup")))
        let host = try makeHost(server: server)
        let events = await host.events()
        try await host.connect()

        #expect(await server.sent("printer.objects.subscribe").isEmpty)
        #expect(await host.currentState.klippy.state == .startup)

        await server.push(["jsonrpc": "2.0", "method": "notify_klippy_ready"])
        #expect(await eventually { await server.sent("printer.objects.subscribe").count == 1 })
        #expect(await eventually { await host.currentState.print.state == .printing })
        #expect(await host.currentState.klippy.state == .ready)

        await server.push(["jsonrpc": "2.0", "method": "notify_gcode_response", "params": ["// probe at 10,10 is z=0.1"]])
        await server.push(["jsonrpc": "2.0", "method": "notify_klippy_shutdown"])
        #expect(await eventually { await host.currentState.klippy.state == .shutdown })

        var received: [PrinterEvent] = []
        for await event in events {
            if case .connection = event { continue }
            received.append(event)
            if event == .klippyShutdown { break }
        }
        #expect(received == [.klippyReady, .gcodeResponse("// probe at 10,10 is z=0.1"), .klippyShutdown])
        await host.disconnect()
    }

    @Test("Reads decode leniently from the docs' shapes")
    func reads() async throws {
        let server = try MockMoonraker()
        await server.setReply("printer.info", .result(try fixture("printer_info")))
        await server.setReply("server.files.list", .result(try fixture("files_list")))
        await server.setReply("server.webcams.list", .result(try fixture("webcams_list")))
        await server.setReply("printer.objects.list", .result(["objects": ["webhooks", "extruder", "gcode_macro PRINT_START"]]))
        let host = try makeHost(server: server)
        try await host.connect()

        let server_ = try await host.serverInfo()
        #expect(server_.klippyState == .ready)
        #expect(server_.moonrakerVersion == "v0.9.3-0-g0000000")
        #expect(server_.components.contains("webcam"))

        let printer = try await host.printerInfo()
        #expect(printer.state == .ready)
        #expect(printer.softwareVersion == "v0.12.0-0-g0000000")
        #expect(printer.configFile == "/home/pi/printer_data/config/printer.cfg")

        let files = try await host.files(root: "gcodes")
        #expect(files.map(\.path) == ["cube.gcode", "parts/bracket.gcode", "legacy.gcode"])
        #expect(files[1].size == 2_500_000)
        #expect(files[0].modified == Date(timeIntervalSince1970: 1733700000.5))
        #expect(await server.sent("server.files.list").first?["params"]?["root"] == "gcodes")

        let cams = try await host.webcams()
        let cam = try #require(cams.first)
        #expect(cam.name == "bed")
        #expect(cam.rotation == 90)
        #expect(cam.flipVertical == true)
        #expect(cam.targetFPS == 15)
        #expect(Webcam.resolve(cam.streamURL, against: host.configuration.endpoint.baseURL)?.absoluteString
            == "http://printer.local:7125/webcam/?action=stream")

        #expect(try await host.objectNames().contains("gcode_macro PRINT_START"))
        await host.disconnect()
    }

    @Test("Job control and G-code use Moonraker's method names (mock only)")
    func jobControl() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        try await host.startPrint(filename: "cube.gcode")
        try await host.pausePrint()
        try await host.resumePrint()
        try await host.cancelPrint()
        try await host.emergencyStop()
        try await host.runGCode("M117 hello")

        let methods = await server.sentMethods.dropFirst(3)
        #expect(Array(methods) == [
            "printer.print.start", "printer.print.pause", "printer.print.resume",
            "printer.print.cancel", "printer.emergency_stop", "printer.gcode.script",
        ])
        #expect(await server.sent("printer.print.start").first?["params"]?["filename"] == "cube.gcode")
        #expect(await server.sent("printer.gcode.script").first?["params"]?["script"] == "M117 hello")
        #expect(await server.sent("printer.emergency_stop").first?["params"] == nil)
        await host.disconnect()
    }

    @Test("Calls before connecting fail with notConnected")
    func notConnected() async throws {
        let host = try makeHost(server: try MockMoonraker())
        await #expect(throws: PrinterError.notConnected) { try await host.serverInfo() }
    }
}
