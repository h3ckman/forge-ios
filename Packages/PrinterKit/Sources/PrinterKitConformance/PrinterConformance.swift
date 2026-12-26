// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// The printer conformance kit (forge D-39): shared checks every connector passes
/// against its recorded sessions, for each capability it claims. A new connector is a
/// self-contained contribution: its code, its recorded sessions, and one test that
/// runs this kit (D-43).
///
/// ```swift
/// @Test func conformance() async throws {
///     let session = try RecordedSession(contentsOf: url)
///     let report = await PrinterConformance.run(session) { replay, reconnect in
///         MyConnection(endpoint: …, transport: replay, http: replay, reconnect: reconnect)
///     }
///     #expect(report.failures.isEmpty, "\(report)")
/// }
/// ```
///
/// The checks: it connects and reports the session's identity; every capability it
/// claims has its protocol adopted (and only immediate stops claim
/// `emergencyStopping`); the snapshot matches the session's `expect.snapshot`; an
/// upload without `startPrint` lands and starts nothing; job control reaches the
/// host, and a command the session says it refuses throws `PrinterError.notAllowed`; an
/// emergency stop goes through while another command is still pending and never as
/// `M112`; a dropped socket reconnects; disconnecting stays disconnected.
public enum PrinterConformance {
    /// Builds the connection under test, wired to the replay for both its socket and
    /// HTTP, with the given (fast) reconnect policy.
    public typealias Factory = @Sendable (ReplayServer, ReconnectPolicy) throws -> any PrinterConnection

    public static let fastReconnect = ReconnectPolicy(initialDelay: .milliseconds(10), maximumDelay: .milliseconds(50))

    /// Every check. It sends the job commands and an upload, so the session needs the
    /// host's replies to them.
    public static func run(_ session: RecordedSession, timeout: Duration = .seconds(2), make: Factory) async -> ConformanceReport {
        await run(session, timeout: timeout, make: make) { connection, replay, report in
            await checkUpload(connection, session, &report)
            await checkJobControl(connection, session, replay, &report)
            await checkEmergencyStop(connection, replay, &report)
        }
    }

    /// The checks that only read, for a session recorded without sending the host a
    /// command (`pk-probe --record`): everything but uploads, job control and the
    /// emergency stop.
    public static func runReadOnly(_ session: RecordedSession, timeout: Duration = .seconds(2), make: Factory) async -> ConformanceReport {
        await run(session, timeout: timeout, make: make) { _, _, _ in }
    }

    private static func run(
        _ session: RecordedSession, timeout: Duration, make: Factory,
        commands: (any PrinterConnection, ReplayServer, inout ConformanceReport) async -> Void
    ) async -> ConformanceReport {
        var report = ConformanceReport(session: session.name, connector: session.connector)
        let replay = ReplayServer(session: session)
        let connection: any PrinterConnection
        do {
            connection = try make(replay, fastReconnect)
        } catch {
            report.fail("make", "couldn't build the connection: \(error)")
            return report
        }

        // Connect
        do {
            try await connection.connect()
            let state = await connection.connectionState
            report.check("connect", state == .connected, "state after connect() is \(state)")
        } catch {
            report.fail("connect", "connect() threw \(error)")
            return report
        }

        await checkIdentity(connection, session, timeout: timeout, &report)
        await checkCapabilities(connection, session, &report)
        await checkSnapshot(connection, session, timeout: timeout, &report)
        await commands(connection, replay, &report)
        if session.hasSocket { await checkReconnect(connection, replay, timeout: timeout, &report) }

        // Disconnect
        let opens = await replay.openCount
        await connection.disconnect()
        let state = await connection.connectionState
        report.check("disconnect", state == .disconnected, "state after disconnect() is \(state)")
        try? await Task.sleep(for: .milliseconds(80))
        let reopened = await replay.openCount
        report.check("disconnect", reopened == opens, "it opened \(reopened - opens) socket(s) after disconnect()")
        return report
    }

    // MARK: - Checks

    static func checkIdentity(_ connection: any PrinterConnection, _ session: RecordedSession, timeout: Duration, _ report: inout ConformanceReport) async {
        let connector = await connection.identity.connector
        report.check("identity", connector == session.connector, "connector is \(connector), the session says \(session.connector)")
        guard let expected = session.expect["identity"]?.objectValue else { return }
        // Some of it arrives after connect() returns (pushed firmware data), so wait for it.
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        var mismatches: [String] = []
        repeat {
            let identity = await connection.identity
            let actual: [String: String?] = [
                "connector": identity.connector.rawValue, "printerModel": identity.printerModel,
                "firmware": identity.firmware, "host": identity.host, "hostname": identity.hostname,
            ]
            mismatches = expected.compactMap { key, value in
                let got = actual[key] ?? nil
                return value.stringValue == got ? nil : "identity.\(key) is \(got ?? "nil"), expected \(value)"
            }
            if mismatches.isEmpty { break }
            try? await Task.sleep(for: .milliseconds(5))
        } while clock.now < deadline
        report.check("identity", mismatches.isEmpty, mismatches.sorted().joined(separator: "; "))
    }

    static func checkCapabilities(_ connection: any PrinterConnection, _ session: RecordedSession, _ report: inout ConformanceReport) async {
        let claimed = await connection.capabilities
        for capability in claimed {
            report.check("capabilities", capability.isAdopted(by: connection), "claims \(capability.rawValue) without adopting its protocol")
        }
        if let expected = session.expect["capabilities"]?.arrayValue {
            let names = Set(expected.compactMap(\.stringValue))
            let got = Set(claimed.map(\.rawValue))
            report.check("capabilities", names == got, "capabilities are \(got.sorted()), expected \(names.sorted())")
        }
        for name in session.expect["notAdopted"]?.arrayValue?.compactMap(\.stringValue) ?? [] {
            guard let capability = PrinterCapability(rawValue: name) else {
                report.fail("capabilities", "unknown capability \(name) in the session")
                continue
            }
            report.check("capabilities", !capability.isAdopted(by: connection), "adopts \(name), which the session rules out")
        }
    }

    static func checkSnapshot(_ connection: any PrinterConnection, _ session: RecordedSession, timeout: Duration, _ report: inout ConformanceReport) async {
        guard let expected = session.expect["snapshot"] else { return }
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        var mismatches: [String] = []
        repeat {
            mismatches = snapshotMismatches(await connection.currentSnapshot, expected)
            if mismatches.isEmpty { break }
            try? await Task.sleep(for: .milliseconds(5))
        } while clock.now < deadline
        report.check("snapshot", mismatches.isEmpty, mismatches.joined(separator: "; "))

        // The stream starts with the current snapshot.
        let stream = await connection.snapshots()
        var iterator = stream.makeAsyncIterator()
        let first = await iterator.next()
        report.check("snapshot", first != nil, "snapshots() didn't start with the current snapshot")
    }

    static func snapshotMismatches(_ snapshot: PrinterSnapshot, _ expected: JSONValue) -> [String] {
        var result: [String] = []
        func compare(_ key: String, _ got: JSONValue?, _ want: JSONValue) {
            if !JSONMatch.matches(want, got ?? .null) { result.append("\(key) is \(got.map { "\($0)" } ?? "nil"), expected \(want)") }
        }
        if let want = expected["firmware"] { compare("firmware", .string(name(of: snapshot.firmware)), want) }
        if let want = expected["progress"] { compare("progress", snapshot.progress.map(JSONValue.number), want) }
        if let want = expected["job"] {
            if want == .null {
                if snapshot.job != nil { result.append("job should be nil") }
            } else if let job = snapshot.job {
                var got: [String: JSONValue] = ["state": .string(name(of: job.state))]
                if let file = job.file { got["file"] = .string(file) }
                if let layer = job.layer { got["layer"] = .number(Double(layer)) }
                if let count = job.layerCount { got["layerCount"] = .number(Double(count)) }
                if let left = job.timeLeft { got["timeLeft"] = .number(left) }
                compare("job", .object(got), want)
            } else {
                result.append("job is nil, expected \(want)")
            }
        }
        for want in expected["heaters"]?.arrayValue ?? [] {
            guard let id = want["id"]?.stringValue else { continue }
            guard let heater = snapshot.heater(id) else {
                result.append("no heater \(id) (have \(snapshot.heaters.map(\.id)))")
                continue
            }
            var got: [String: JSONValue] = ["id": .string(heater.id), "role": .string(name(of: heater.role))]
            if let actual = heater.actual { got["actual"] = .number(actual) }
            if let target = heater.target { got["target"] = .number(target) }
            compare("heater \(id)", .object(got), want)
        }
        if let order = expected["heaterOrder"]?.arrayValue?.compactMap(\.stringValue) {
            let got = snapshot.heaters.map(\.id)
            if got != order { result.append("heaters are ordered \(got), expected \(order)") }
        }
        return result
    }

    static func checkUpload(_ connection: any PrinterConnection, _ session: RecordedSession, _ report: inout ConformanceReport) async {
        guard let uploader = connection as? any FileUploading, await connection.capabilities.contains(.fileUploading),
              let expected = session.expect["upload"] else { return }
        let data = Data("; conformance\nG28\nM117 PrinterKit\n".utf8)
        do {
            let result = try await uploader.upload(data, filename: "conformance.gcode", options: UploadOptions())
            report.check("upload", !result.printStarted, "an upload without startPrint started a print")
            if let path = expected["path"]?.stringValue {
                report.check("upload", result.file.path == path, "uploaded to \(result.file.path), expected \(path)")
            }
        } catch {
            report.fail("upload", "upload threw \(error)")
        }
    }

    static func checkJobControl(_ connection: any PrinterConnection, _ session: RecordedSession, _ replay: ReplayServer, _ report: inout ConformanceReport) async {
        guard let jobs = connection as? any JobControlling, await connection.capabilities.contains(.jobControlling) else { return }
        let steps: [(String, () async throws -> Void)] = [
            ("pause", { try await jobs.pausePrint() }),
            ("resume", { try await jobs.resumePrint() }),
            ("cancel", { try await jobs.cancelPrint() }),
        ]
        let refused = session.expect["refuses"]?.arrayValue?.compactMap(\.stringValue) ?? []
        for name in refused where !steps.contains(where: { $0.0 == name }) {
            report.fail("job control", "unknown command \(name) in the session's refuses")
        }
        for (name, step) in steps {
            let before = await replay.traffic.count
            do {
                try await step()
                report.check("job control", !refused.contains(name), "\(name) succeeded, but the session says the host refuses it")
            } catch PrinterError.notAllowed where refused.contains(name) {
                report.check("job control", true, "")
            } catch {
                report.fail("job control", "\(name) threw \(error)")
            }
            if await replay.traffic.count == before { report.fail("job control", "\(name) sent nothing to the host") }
        }
    }

    static func checkEmergencyStop(_ connection: any PrinterConnection, _ replay: ReplayServer, _ report: inout ConformanceReport) async {
        guard let stopper = connection as? any EmergencyStopping else { return }
        report.check("emergency stop", await connection.capabilities.contains(.emergencyStopping),
                     "adopts EmergencyStopping but doesn't list it in capabilities")

        // Immediacy: with a command still pending (the host isn't answering it), the
        // stop must still go through.
        var pending: Task<Void, Never>?
        if let console = connection as? any GCodeConsole {
            await replay.holdNextMessage()
            pending = Task { try? await console.sendGCode("G4 P600000") }
            let clock = ContinuousClock()
            let deadline = clock.now + .seconds(1)
            while await replay.heldCount == 0, clock.now < deadline { try? await Task.sleep(for: .milliseconds(2)) }
        }
        let start = await replay.traffic.count
        do {
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await stopper.emergencyStop() }
                group.addTask {
                    try await Task.sleep(for: .seconds(1))
                    throw PrinterError.timeout(method: "emergencyStop")
                }
                defer { group.cancelAll() }
                try await group.next()
            }
        } catch {
            report.fail("emergency stop", "emergencyStop() didn't complete while another command was pending: \(error)")
        }
        let sent = await replay.traffic.dropFirst(start)
        report.check("emergency stop", !sent.isEmpty, "emergencyStop() sent nothing to the host")
        report.check("emergency stop", !sent.contains { $0.text.contains("M112") }, "emergencyStop() sent a queued M112")
        await replay.releaseHeld()
        pending?.cancel()
    }

    static func checkReconnect(_ connection: any PrinterConnection, _ replay: ReplayServer, timeout: Duration, _ report: inout ConformanceReport) async {
        let events = await connection.events()
        let opens = await replay.openCount
        await replay.failOpens(1)
        await replay.dropSockets()
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            if await replay.openCount >= opens + 2, await connection.connectionState == .connected { break }
            try? await Task.sleep(for: .milliseconds(5))
        }
        let state = await connection.connectionState
        report.check("reconnect", state == .connected, "state after a dropped socket is \(state)")
        report.check("reconnect", await replay.openCount >= opens + 2, "it didn't retry after a failed reopen")

        guard state == .connected else { return }
        var sawReconnecting = false
        var iterator = events.makeAsyncIterator()
        while let event = await iterator.next() {
            if case .connection(.reconnecting) = event { sawReconnecting = true }
            if case .connection(.connected) = event { break }
        }
        report.check("reconnect", sawReconnecting, "no .reconnecting event before reconnecting")
    }

    // MARK: - Names used in sessions

    public static func name(of state: FirmwareState) -> String {
        switch state {
        case .unknown: "unknown"
        case .starting: "starting"
        case .ready: "ready"
        case .halted: "halted"
        case .disconnected: "disconnected"
        }
    }

    public static func name(of state: JobState) -> String {
        switch state {
        case .idle: "idle"
        case .printing: "printing"
        case .paused: "paused"
        case .complete: "complete"
        case .cancelled: "cancelled"
        case .error: "error"
        case .other(let value): value
        }
    }

    /// `nozzle0`, `bed`, `chamber`, `other:<name>`.
    public static func name(of role: HeaterRole) -> String {
        switch role {
        case .nozzle(let n): "nozzle\(n)"
        case .bed: "bed"
        case .chamber: "chamber"
        case .other(let name): "other:\(name)"
        }
    }
}

/// What a conformance run found.
public struct ConformanceReport: Sendable, CustomStringConvertible {
    public var session: String
    public var connector: ConnectorID
    public private(set) var passed: [String] = []
    public private(set) var failures: [String] = []

    public var isPassing: Bool { failures.isEmpty }

    mutating func check(_ name: String, _ condition: Bool, _ message: @autoclosure () -> String) {
        if condition { passed.append(name) } else { fail(name, message()) }
    }

    mutating func fail(_ name: String, _ message: String) {
        failures.append("\(name): \(message)")
    }

    public var description: String {
        let header = "\(connector) · \(session): \(passed.count) passed, \(failures.count) failed"
        return ([header] + failures.map { "  ✗ " + $0 }).joined(separator: "\n")
    }
}
