// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit

@Suite("JSONValue")
struct JSONValueTests {
    @Test("Numbers stay numbers and booleans stay booleans")
    func numbersAndBools() throws {
        let value = try JSONValue(parsing: Data(#"{"a": 1, "b": true, "c": 0, "d": false, "e": 1.5, "f": null}"#.utf8))
        #expect(value["a"] == .number(1))
        #expect(value["b"] == .bool(true))
        #expect(value["c"] == .number(0))
        #expect(value["d"] == .bool(false))
        #expect(value["e"] == .number(1.5))
        #expect(value["f"] == .null)
        #expect(String(decoding: try JSONValue.object(["id": 7]).encoded(), as: UTF8.self) == #"{"id":7}"#)
    }

    @Test("Merging replaces leaves and arrays, and merges objects")
    func merge() {
        let base: JSONValue = ["a": ["x": 1, "y": 2], "list": [1, 2, 3], "keep": "yes"]
        let diff: JSONValue = ["a": ["y": 3], "list": [9]]
        #expect(base.merging(diff) == ["a": ["x": 1, "y": 3], "list": [9], "keep": "yes"])
    }
}

@Suite("PrinterEndpoint")
struct EndpointTests {
    @Test("Accepts the URLs people type", arguments: [
        ("ws://forge-pi.local/websocket", "http://forge-pi.local", "ws://forge-pi.local/websocket"),
        ("forge-pi.local", "http://forge-pi.local", "ws://forge-pi.local/websocket"),
        ("http://forge-pi.local:7125/", "http://forge-pi.local:7125", "ws://forge-pi.local:7125/websocket"),
        ("wss://printer.example.ts.net/websocket", "https://printer.example.ts.net", "wss://printer.example.ts.net/websocket"),
        ("https://host/moonraker/websocket?token=x", "https://host/moonraker", "wss://host/moonraker/websocket"),
        ("http://octopi.local/sockjs/websocket", "http://octopi.local", "ws://octopi.local/websocket"),
    ])
    func parse(input: String, base: String, socket: String) throws {
        let endpoint = try PrinterEndpoint(input)
        #expect(endpoint.baseURL.absoluteString == base)
        #expect(endpoint.webSocketURL(path: "/websocket").absoluteString == socket)
        #expect(endpoint.httpURL(path: "/server/files/upload").absoluteString == base + "/server/files/upload")
    }

    @Test("HTTP paths may carry a query")
    func query() throws {
        let endpoint = try PrinterEndpoint("octopi.local")
        #expect(endpoint.httpURL(path: "/api/files/local?recursive=true").absoluteString == "http://octopi.local/api/files/local?recursive=true")
        #expect(encodePathSegments("parts/my bracket#2.gcode") == "parts/my%20bracket%232.gcode")
    }

    @Test("Rejects other schemes")
    func reject() {
        #expect(throws: PrinterError.self) { try PrinterEndpoint("ftp://host") }
    }
}

@Suite("ReconnectPolicy")
struct ReconnectPolicyTests {
    @Test("Delays grow exponentially up to the cap")
    func delays() {
        let policy = ReconnectPolicy(initialDelay: .seconds(1), multiplier: 2, maximumDelay: .seconds(10))
        #expect((1...6).map(policy.delay(forAttempt:)) == [.seconds(1), .seconds(2), .seconds(4), .seconds(8), .seconds(10), .seconds(10)])
    }
}

@Suite("KlipperState")
struct PrinterStateTests {
    @Test("Unknown states and wrong types decode leniently")
    func lenient() {
        let state = KlipperState(raw: [
            "print_stats": ["state": "something_new", "filename": 42],
            "toolhead": ["position": [1, 2], "homed_axes": "zx"],
            "webhooks": ["state": "ready"],
        ])
        #expect(state.print.state == .other("something_new"))
        #expect(state.print.filename == nil)
        #expect(state.toolhead.position == nil)
        #expect(state.toolhead.homedAxes == [.x, .z])
        #expect(state.klippy.state == .ready)
        #expect(state.extruder.temperature == nil)
        #expect(state.snapshot.job?.state == .other("something_new"))
        #expect(state.snapshot.firmware == .ready)
        #expect(state.snapshot.heaters.isEmpty)
    }
}
