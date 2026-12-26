// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
import PrinterKit
import PrinterKitConformance

/// Every connector against its recorded sessions (forge D-39). Adding a connector means
/// adding its sessions under `Sessions/<connector>/` and a test here.
@Suite("Printer conformance")
struct ConformanceTests {
    static func session(_ connector: String, _ name: String) throws -> RecordedSession {
        guard let root = Bundle.module.resourceURL?.appendingPathComponent("Sessions") else { throw FixtureError.missing("Sessions") }
        return try RecordedSession(contentsOf: root.appendingPathComponent(connector).appendingPathComponent(name + ".json"))
    }

    @Test("Moonraker passes the kit", arguments: ["printing", "klippy-startup", "idle"])
    func moonraker(_ name: String) async throws {
        let report = await PrinterConformance.run(try Self.session("moonraker", name)) { replay, reconnect in
            MoonrakerConnection(
                configuration: .init(endpoint: try PrinterEndpoint("http://printer.local:7125"), requestTimeout: .seconds(2), reconnect: reconnect),
                transport: replay, http: replay
            )
        }
        #expect(report.isPassing, "\(report)")
        #expect(report.passed.contains("emergency stop"))
        #expect(report.passed.contains("reconnect"))
    }

    /// Recorded from OctoPrint with its virtual printer by `LiveOctoPrintTests`.
    static let octoPrintRecordings = ["2-0-3-idle", "2-0-3-printing", "2-0-3-serial-closed", "1-11-8-idle", "1-11-8-printing", "1-11-8-serial-closed"]

    @Test("OctoPrint passes the kit", arguments: octoPrintRecordings)
    func octoPrint(_ name: String) async throws {
        let report = await PrinterConformance.run(try Self.session("octoprint", name), make: Self.octoPrint)
        #expect(report.isPassing, "\(report)")
        #expect(report.passed.contains("reconnect"))
        #expect(!report.passed.contains("emergency stop"), "OctoPrint's M112 is queued: no EmergencyStopping")
    }

    @Test("Export passes the kit")
    func export() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pk-conformance-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let report = await PrinterConformance.run(try Self.session("export", "folder")) { _, _ in
            ExportConnection(folder: folder, coordinatesWrites: false)
        }
        #expect(report.isPassing, "\(report)")
        #expect(report.passed.contains("upload"))
    }

    @Test("The kit catches a stop that is only a queued M112")
    func catchesQueuedStop() async throws {
        let session = try RecordedSession(json: [
            "connector": "queued-stop",
            "http": [["method": "POST", "path": "/api/printer/command", "status": 204]],
        ], name: "queued-stop")
        let report = await PrinterConformance.run(session) { replay, _ in QueuedStopConnection(http: replay) }
        #expect(!report.isPassing)
        #expect(report.failures.contains { $0.contains("M112") })
    }

    @Test("The kit catches a capability claimed without its protocol, and a wrong snapshot")
    func catchesMismatches() async throws {
        let session = try RecordedSession(json: [
            "connector": "queued-stop",
            "http": [["method": "POST", "path": "/api/printer/command", "status": 204]],
            "expect": ["snapshot": ["firmware": "ready"]],
        ], name: "liar")
        let report = await PrinterConformance.run(session, timeout: .milliseconds(50)) { replay, _ in
            QueuedStopConnection(http: replay, claimed: [.gcodeConsole, .jobControlling])
        }
        #expect(report.failures.contains { $0.contains("claims jobControlling") })
        #expect(report.failures.contains { $0.hasPrefix("snapshot: firmware") })
    }

    static let octoPrint: PrinterConformance.Factory = { replay, reconnect in
        OctoPrintConnection(
            configuration: .init(endpoint: try PrinterEndpoint("http://octopi.local"), apiKey: "test-key", requestTimeout: .seconds(2), reconnect: reconnect),
            transport: replay, http: replay
        )
    }

    /// An OctoPrint that answers every job command with `jobStatus`.
    static func refusingSession(jobStatus: Double, refuses: JSONValue) throws -> RecordedSession {
        var json = try JSONValue(parsing: Data(contentsOf: #require(
            Bundle.module.resourceURL?.appendingPathComponent("Sessions/octoprint/2-0-3-idle.json")
        )))
        var object = try #require(json.objectValue)
        object["http"] = .array((json["http"]?.arrayValue ?? []).map { route in
            route["path"] == "/api/job" ? ["method": "POST", "path": "/api/job", "status": .number(jobStatus), "body": ["error": "Printer is not printing"]] : route
        })
        object["expect"] = (json["expect"] ?? [:]).merging(["refuses": refuses])
        json = .object(object)
        return try RecordedSession(json: json, name: "refusing")
    }

    @Test("The kit accepts a refusal the session names, and only as a specific error")
    func refusals() async throws {
        let all: JSONValue = ["pause", "resume", "cancel"]
        let refused = await PrinterConformance.run(try Self.refusingSession(jobStatus: 409, refuses: all), make: Self.octoPrint)
        #expect(refused.isPassing, "\(refused)")

        let unnamed = await PrinterConformance.run(try Self.refusingSession(jobStatus: 409, refuses: []), make: Self.octoPrint)
        #expect(unnamed.failures.count { $0.hasPrefix("job control") } == 3, "\(unnamed)")

        let accepted = await PrinterConformance.run(try Self.refusingSession(jobStatus: 204, refuses: all), make: Self.octoPrint)
        #expect(accepted.failures.count { $0.hasPrefix("job control") } == 3, "\(accepted)")

        let wrongError = await PrinterConformance.run(try Self.refusingSession(jobStatus: 500, refuses: all), make: Self.octoPrint)
        #expect(wrongError.failures.count { $0.hasPrefix("job control") } == 3, "\(wrongError)")

        let misspelled = await PrinterConformance.run(try Self.refusingSession(jobStatus: 204, refuses: ["puase"]), make: Self.octoPrint)
        #expect(misspelled.failures.contains { $0.contains("puase") }, "\(misspelled)")
    }
}

/// A connector that does it wrong: its "emergency stop" is an `M112` sent through the
/// same queue as every other command.
actor QueuedStopConnection: PrinterConnection, GCodeConsole, EmergencyStopping {
    let http: any HTTPClient
    let identity = PrinterIdentity(connector: ConnectorID("queued-stop"))
    let capabilities: Set<PrinterCapability>
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot = PrinterSnapshot()

    init(http: any HTTPClient, claimed: Set<PrinterCapability> = [.gcodeConsole, .emergencyStopping]) {
        self.http = http
        capabilities = claimed
    }

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> {
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterSnapshot.self)
        continuation.yield(currentSnapshot)
        return stream
    }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { $0.finish() } }

    func sendGCode(_ script: String) async throws {
        _ = try await http.send(HTTPRequest(method: "POST", url: URL(string: "http://printer.invalid/api/printer/command")!, body: Data(script.utf8)))
    }

    func emergencyStop() async throws { try await sendGCode("M112") }
}
