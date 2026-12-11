// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit

/// Everything here runs against `MockMoonraker`; no request leaves the process.
@Suite("MoonrakerConnection")
struct MoonrakerConnectionTests {
    @Test("Connect identifies with client info and API key, reads the printer, then subscribes")
    func identify() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        #expect(await host.connectionState == .connected)
        #expect(await host.connectionID == 1730367696)

        let request = try #require(await server.requests.first)
        #expect(request.url.absoluteString == "ws://printer.local:7125/websocket")
        #expect(request.headers["X-Api-Key"] == "test-api-key")

        #expect(await server.sentMethods == [
            "server.connection.identify", "server.info", "printer.info", "printer.objects.list", "printer.objects.subscribe",
        ])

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

        let identity = await host.identity
        #expect(identity.connector == .moonraker)
        #expect(identity.host == "Moonraker v0.9.3-0-g0000000")
        #expect(identity.firmware == "Klipper v0.12.0-0-g0000000")
        #expect(identity.hostname == "printer-host")

        // server_info lists the webcam and history components; this printer has no exclude_object.
        let capabilities = await host.capabilities
        #expect(capabilities.contains(.webcams))
        #expect(capabilities.contains(.jobHistory))
        #expect(capabilities.contains(.emergencyStopping))
        #expect(!capabilities.contains(.excludingObjects))
        #expect(!capabilities.contains(.materialSystem))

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

    @Test("The subscribe snapshot, then partial updates, merge into one neutral snapshot")
    func subscribeMergesPartialUpdates() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        let first = await host.currentSnapshot
        #expect(first.firmware == .ready)
        #expect(first.job?.state == .printing)
        #expect(first.job?.file == "cube.gcode")
        #expect(first.heater("extruder")?.actual == 209.8)
        #expect(first.heater("extruder")?.target == 210)
        #expect(first.heater(role: .nozzle(0))?.id == "extruder")
        #expect(first.heater(role: .bed)?.id == "heater_bed")
        #expect(first.homedAxes == [.x, .y, .z])
        #expect(first.job?.layer == 3)
        #expect(first.fans.first?.role == .partCooling)
        #expect(first.fans.first?.rpm == nil)

        let snapshots = await host.snapshots()
        await server.push(try fixture("status_update_temps"))
        await server.push(try fixture("status_update_progress"))

        var last: PrinterSnapshot?
        for await snapshot in snapshots {
            last = snapshot
            if snapshot.progress == 0.25 { break }
        }
        let merged = try #require(last)

        // Changed fields took the new values…
        #expect(merged.heater("extruder")?.actual == 210.4)
        #expect(merged.heater("heater_bed")?.actual == 60.1)
        #expect(merged.heater("heater_bed")?.power == 0.25)
        #expect(merged.progress == 0.25)
        #expect(merged.job?.printingTime == 160)
        #expect(merged.job?.layer == 4)
        #expect(merged.position == Position(x: 101.5, y: 109, z: 0.8, e: 1210))
        // …and everything else kept the last value, nested objects included.
        #expect(merged.heater("extruder")?.target == 210)
        #expect(merged.heater("heater_bed")?.target == 60)
        #expect(merged.job?.file == "cube.gcode")
        #expect(merged.job?.layerCount == 50)
        #expect(merged.job?.timeLeft == nil, "Moonraker sends no ETA")
        #expect(merged.homedAxes == [.x, .y, .z])
        #expect(merged.firmware == .ready)
        #expect(merged.speedFactor == 1)
        #expect(merged.vendorRaw["virtual_sdcard"]?["file_size"] == 100000)
        #expect(await host.klipper.eventTime == 578245.3301)

        await host.disconnect()
    }

    @Test("Extra heaters and fans are found, subscribed, ordered, and given roles")
    func extraHeaters() async throws {
        let server = try MockMoonraker()
        await server.setReply("printer.objects.list", .result(["objects": [
            "webhooks", "extruder", "extruder1", "extruder_stepper belt", "heater_bed", "heater_generic chamber",
            "heater_generic dryer", "fan", "heater_fan hotend_fan", "exclude_object",
        ]]))
        var snapshot = try fixture("subscribe_snapshot")
        if case .object(var root) = snapshot, case .object(var status) = root["status"] {
            status["extruder1"] = ["temperature": 25, "target": 0]
            status["heater_generic chamber"] = ["temperature": 35, "target": 40]
            status["heater_generic dryer"] = ["temperature": 45, "target": 50]
            status["heater_fan hotend_fan"] = ["speed": 1]
            status["exclude_object"] = ["objects": [["name": "A", "center": [10, 20]], ["name": "B"]], "excluded_objects": ["B"], "current_object": "A"]
            root["status"] = .object(status)
            snapshot = .object(root)
        }
        await server.setReply("printer.objects.subscribe", .result(snapshot))
        let host = try makeHost(server: server)
        try await host.connect()

        let objects = try #require(await server.sent("printer.objects.subscribe").first?["params"]?["objects"]?.objectValue)
        #expect(objects["extruder1"] == .null)
        #expect(objects["heater_generic chamber"] == .null)
        #expect(objects["heater_fan hotend_fan"] == .null)
        #expect(objects["exclude_object"] == .null)
        #expect(objects["extruder_stepper belt"] == nil)

        let current = await host.currentSnapshot
        #expect(current.heaters.map(\.id) == ["extruder", "extruder1", "heater_bed", "heater_generic chamber", "heater_generic dryer"])
        #expect(current.heaters.map(\.role) == [.nozzle(0), .nozzle(1), .bed, .chamber, .other("dryer")])
        #expect(current.heater(role: .chamber)?.name == "chamber")
        #expect(current.fans.map(\.id) == ["fan", "heater_fan hotend_fan"])
        #expect(current.printObjects == [
            PrintObject(name: "A", isExcluded: false, isCurrent: true, center: [10, 20]),
            PrintObject(name: "B", isExcluded: true, isCurrent: false),
        ])
        #expect(await host.capabilities.contains(.excludingObjects))

        try await host.setTargetTemperature(40, for: "heater_generic chamber")
        try await host.setTargetTemperature(215.4, for: "extruder1")
        try await host.excludeObject("A")
        let scripts = await server.sent("printer.gcode.script").compactMap { $0["params"]?["script"]?.stringValue }
        #expect(scripts == [
            "SET_HEATER_TEMPERATURE HEATER=chamber TARGET=40",
            "SET_HEATER_TEMPERATURE HEATER=extruder1 TARGET=215",
            "EXCLUDE_OBJECT NAME=A",
        ])
        await #expect(throws: PrinterError.self) { try await host.setTargetTemperature(50, for: "toolhead") }
        await #expect(throws: PrinterError.self) { try await host.setTargetTemperature(-5, for: "extruder") }
        await host.disconnect()
    }

    @Test("JSON-RPC errors map to typed errors")
    func requestError() async throws {
        let server = try MockMoonraker()
        await server.setReply("server.files.list", .error(code: 400, message: "Invalid root"))
        await server.setReply("server.webcams.list", .error(code: -32601, message: "Method not found"))
        let host = try makeHost(server: server)
        try await host.connect()
        await server.setReply("printer.info", .error(code: 401, message: "Unauthorized"))

        await #expect(throws: PrinterError.rpc(code: 400, message: "Invalid root")) {
            try await host.files()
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
        #expect(await host.connectionState == .connected)
        await host.disconnect()
    }

    @Test("A request with no reply times out")
    func timeout() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server, requestTimeout: .milliseconds(150))
        try await host.connect()
        await server.setReply("printer.info", .silence)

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
        await server.setReply("machine.system_info", .silence)
        let inFlight = Task { try await host.call("machine.system_info") }
        #expect(await eventually { await server.sent("machine.system_info").count == 1 })

        await server.setFailNextConnects(1)  // first retry fails, second succeeds
        await server.dropCurrent()

        await #expect(throws: PrinterError.connectionClosed) { try await inFlight.value }
        #expect(await eventually { await server.connectCount == 3 })
        #expect(await eventually { await host.connectionState == .connected })

        #expect(await server.sent("server.connection.identify").count == 2)
        #expect(await server.sent("printer.objects.subscribe").count == 2)

        var seen: [ConnectionState] = []
        for await event in events {
            guard case .connection(let state) = event else { continue }
            seen.append(state)
            if seen.filter({ $0 == .connected }).count == 2 { break }
        }
        #expect(seen.first == .connecting)
        #expect(seen.contains(.reconnecting(attempt: 1, delay: .milliseconds(10))))
        #expect(seen.contains(.reconnecting(attempt: 2, delay: .milliseconds(20))))

        // Updates on the new socket still land.
        await server.push(try fixture("status_update_temps"))
        #expect(await eventually { await host.currentSnapshot.heater("extruder")?.actual == 210.4 })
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
        #expect(await host.currentSnapshot.firmware == .starting(message: nil))
        #expect(await host.currentSnapshot.job == nil)
        // No webcam or history component on this host.
        #expect(!(await host.capabilities.contains(.webcams)))

        await server.push(["jsonrpc": "2.0", "method": "notify_klippy_ready"])
        #expect(await eventually { await server.sent("printer.objects.subscribe").count == 1 })
        #expect(await eventually { await host.currentSnapshot.job?.state == .printing })
        #expect(await host.currentSnapshot.firmware == .ready)

        await server.push(["jsonrpc": "2.0", "method": "notify_gcode_response", "params": ["// probe at 10,10 is z=0.1"]])
        await server.push(["jsonrpc": "2.0", "method": "notify_klippy_shutdown"])
        #expect(await eventually { await host.currentSnapshot.firmware == .halted(message: nil) })
        await server.push(["jsonrpc": "2.0", "method": "notify_status_update", "params": [["webhooks": ["state_message": "Emergency stop"]], 1]])
        #expect(await eventually { await host.currentSnapshot.firmware == .halted(message: "Emergency stop") })

        var received: [PrinterEvent] = []
        for await event in events {
            switch event {
            case .firmware, .console: received.append(event)
            default: continue
            }
            if event == .firmware(.halted(message: "Emergency stop")) { break }
        }
        #expect(received == [
            .firmware(.starting(message: nil)), .firmware(.ready), .console("// probe at 10,10 is z=0.1"),
            .firmware(.halted(message: nil)), .firmware(.halted(message: "Emergency stop")),
        ])
        await host.disconnect()
    }

    @Test("Reads decode leniently from the docs' shapes")
    func reads() async throws {
        let server = try MockMoonraker()
        await server.setReply("server.files.list", .result(try fixture("files_list")))
        await server.setReply("server.webcams.list", .result(try fixture("webcams_list")))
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
        #expect(files[1].name == "bracket.gcode")
        #expect(files[0].modified == Date(timeIntervalSince1970: 1733700000.5))
        #expect(await server.sent("server.files.list").first?["params"]?["root"] == "gcodes")
        // The neutral list is newest first.
        let sorted = try await host.files()
        #expect(sorted.first?.modified == sorted.compactMap(\.modified).max())

        let cams = try await host.webcams()
        let cam = try #require(cams.first)
        #expect(cam.name == "bed")
        #expect(cam.rotation == 90)
        #expect(cam.flipVertical == true)
        #expect(cam.targetFPS == 15)
        #expect(cam.streamURL?.absoluteString == "http://printer.local:7125/webcam/?action=stream")

        #expect(try await host.macros() == [Macro(name: "PRINT_START")])
        await host.disconnect()
    }

    @Test("Job control, E-stop, recovery and G-code use Moonraker's method names (mock only)")
    func jobControl() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        try await host.startPrint("cube.gcode")
        try await host.pausePrint()
        try await host.resumePrint()
        try await host.cancelPrint()
        try await host.emergencyStop()
        try await host.perform(.firmwareRestart)
        try await host.sendGCode("M117 hello")

        let methods = await server.sentMethods.dropFirst(5)
        #expect(Array(methods) == [
            "printer.print.start", "printer.print.pause", "printer.print.resume",
            "printer.print.cancel", "printer.emergency_stop", "printer.firmware_restart", "printer.gcode.script",
        ])
        #expect(await server.sent("printer.print.start").first?["params"]?["filename"] == "cube.gcode")
        #expect(await server.sent("printer.gcode.script").first?["params"]?["script"] == "M117 hello")
        #expect(await server.sent("printer.emergency_stop").first?["params"] == nil)
        await host.disconnect()
    }

    @Test("Motion and macros become G-code that restores the G-code state (mock only)")
    func motion() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()

        try await host.home([])
        try await host.home([.z, .x])
        try await host.jog(.y, by: -2.5, speed: nil)
        try await host.disableMotors()
        try await host.runMacro("print_start", parameters: ["bed": "60"])
        // The nozzle (209.8 °C) is hot enough.
        try await host.extrude(5, speed: nil)

        let scripts = await server.sent("printer.gcode.script").compactMap { $0["params"]?["script"]?.stringValue }
        #expect(scripts == [
            "G28",
            "G28 X Z",
            "SAVE_GCODE_STATE NAME=_forge_jog\nG91\nG1 Y-2.5 F6000\nRESTORE_GCODE_STATE NAME=_forge_jog",
            "M84",
            "PRINT_START BED=60",
            "SAVE_GCODE_STATE NAME=_forge_extrude\nM83\nG1 E5 F300\nRESTORE_GCODE_STATE NAME=_forge_extrude",
        ])
        await #expect(throws: PrinterError.self) { try await host.runMacro("BAD\nM112", parameters: [:]) }
        await host.disconnect()
    }

    @Test("Extruding with a cold nozzle is refused before anything is sent")
    func coldExtrude() async throws {
        let server = try MockMoonraker()
        let host = try makeHost(server: server)
        try await host.connect()
        await server.push(["jsonrpc": "2.0", "method": "notify_status_update", "params": [["extruder": ["temperature": 24.0]], 1]])
        #expect(await eventually { await host.currentSnapshot.heater("extruder")?.actual == 24 })
        await #expect(throws: PrinterError.notAllowed("The nozzle is too cold to extrude.")) { try await host.extrude(5, speed: nil) }
        #expect(await server.sent("printer.gcode.script").isEmpty)
        await host.disconnect()
    }

    @Test("History maps Moonraker's job statuses")
    func history() async throws {
        let server = try MockMoonraker()
        await server.setReply("server.history.list", .result(["count": 2, "jobs": [
            ["job_id": "000002", "filename": "cube.gcode", "status": "completed", "start_time": 1733700000, "end_time": 1733703600, "print_duration": 3500, "filament_used": 3100],
            ["job_id": "000001", "filename": "bracket.gcode", "status": "klippy_shutdown", "start_time": 1733600000],
        ]]))
        let host = try makeHost(server: server)
        try await host.connect()
        let jobs = try await host.history(limit: 10)
        #expect(jobs.map(\.state) == [.complete, .error])
        #expect(jobs.map(\.hostStatus) == ["completed", "klippy_shutdown"])
        #expect(jobs.first?.printingTime == 3500)
        #expect(await server.sent("server.history.list").first?["params"]?["order"] == "desc")
        await host.disconnect()
    }

    @Test("Logs: the logs root, newest first, and the end of a long log by Range")
    func logs() async throws {
        let server = try MockMoonraker()
        await server.setReply("server.files.list", .result([
            ["path": "klippy.log.2026-12-09", "modified": 1796878799.2, "size": 1922598, "permissions": "r"],
            ["path": "klippy.log", "modified": 1796960340.3, "size": 17553441, "permissions": "r"],
        ]))
        let http = MockHTTPClient(response: HTTPResponse(status: 206, headers: ["content-range": "bytes 17553341-17553440/17553441"], body: Data("cut line\nStats 1.0: whole\n".utf8)))
        let host = try makeHost(server: server, http: http)
        try await host.connect()
        #expect(try await host.logFiles().map(\.path) == ["klippy.log", "klippy.log.2026-12-09"])
        #expect(await server.sent("server.files.list").first?["params"]?["root"] == "logs")

        let tail = try await host.readLog("klippy.log", lastBytes: 100)
        #expect(tail.isTail)
        #expect(tail.totalBytes == 17553441)
        #expect(tail.text == "cut line\nStats 1.0: whole\n")
        let request = try #require(await http.requests.last)
        #expect(request.method == "GET")
        #expect(request.url.absoluteString == "http://printer.local:7125/server/files/logs/klippy.log")
        #expect(request.headers["Range"] == "bytes=-100")
        #expect(request.headers["X-Api-Key"] == "test-api-key")
        #expect(await host.capabilities.contains(.logReading))
        await host.disconnect()
    }

    @Test("A host that ignores Range sends the whole log; only its end is kept")
    func logsWithoutRange() async throws {
        let http = MockHTTPClient(response: HTTPResponse(status: 200, body: Data("0123456789".utf8)))
        let host = try makeHost(server: try MockMoonraker(), http: http)
        let tail = try await host.readLog("moonraker.log", lastBytes: 4)
        #expect(tail.text == "6789")
        #expect(tail.isTail)
        #expect(tail.totalBytes == 10)
        let whole = try await host.readLog("moonraker.log", lastBytes: nil)
        #expect(whole.text == "0123456789")
        #expect(!whole.isTail)
        #expect(await http.requests.last?.headers["Range"] == nil)
    }

    @Test("Calls before connecting fail with notConnected")
    func notConnected() async throws {
        let host = try makeHost(server: try MockMoonraker())
        await #expect(throws: PrinterError.notConnected) { try await host.serverInfo() }
    }
}
