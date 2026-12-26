// SPDX-License-Identifier: MPL-2.0
//
// pk-probe: a read-only check of a printer host from the terminal.
//
//   swift run pk-probe <url> [--connector moonraker|octoprint] [--api-key KEY] [--seconds N] [--doctor | --record FILE]
//   swift run pk-probe doctor <folder>
//
// It connects, prints the identity and capabilities the connector reports, then the
// neutral snapshots for a few seconds. It never sends anything that moves the
// printer, heats it, or starts a print. Moonraker: identify, server.info,
// printer.info, printer.objects.list, printer.objects.subscribe. OctoPrint:
// GET /api/version and /api/connection, a passive login, and the push socket.
// The API key can also come from MOONRAKER_API_KEY or OCTOPRINT_API_KEY.
//
// --record FILE writes what the host answered and pushed as a recorded session for
// PrinterKit's tests (`RecordedSession`). It reads the files, cameras and history too, and
// still only reads: the recorder turns down anything else before it's sent. The file
// holds no keys, names, addresses or paths. It's played back before it's written, and a
// session that doesn't play back the same isn't written.
//
// --doctor also reads the job history and the host's logs (read only) and prints the
// printer doctor's findings (forge D-50). `doctor <folder>` runs the same checks on
// files saved from a host: `history.json` (the `server/history/list` reply) and any
// `klippy.log*` and `moonraker.log*`.
import Foundation
import PrinterDoctor
import PrinterKit
import PrinterKitConformance

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("pk-probe: \(message)\n".utf8))
    exit(1)
}

let usage = "usage: pk-probe <url> [--connector moonraker|octoprint] [--api-key KEY] [--seconds N] [--doctor | --record FILE]\n       pk-probe doctor <folder>"
var arguments = Array(CommandLine.arguments.dropFirst())
var doctor = false

if arguments.first == "doctor" {
    guard arguments.count == 2 else { fail(usage) }
    let folder = URL(fileURLWithPath: arguments[1])
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    var history: [JobRecord] = []
    if let data = try? Data(contentsOf: folder.appendingPathComponent("history.json")), let json = try? JSONValue(parsing: data) {
        let jobs = json["result"]?["jobs"]?.arrayValue ?? json["jobs"]?.arrayValue ?? []
        history = jobs.compactMap { JobRecord(moonraker: $0) }
    }
    let logs: [LogDocument] = names.sorted().compactMap { name in
        guard let source = LogSource(fileName: name), let data = FileManager.default.contents(atPath: folder.appendingPathComponent(name).path) else { return nil }
        return LogDocument(source: source, name: name, text: String(decoding: data, as: UTF8.self))
    }
    report(PrinterDoctor().diagnose(history: history, logs: logs))
    exit(0)
}
var urlString: String?
var connector = ConnectorID.moonraker
var apiKey: String?
var seconds = 5.0
var recordingFile: URL?

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--api-key":
        guard !arguments.isEmpty else { fail(usage) }
        apiKey = arguments.removeFirst()
    case "--connector":
        guard !arguments.isEmpty else { fail(usage) }
        connector = ConnectorID(arguments.removeFirst().lowercased())
    case "--seconds":
        guard !arguments.isEmpty, let value = Double(arguments.removeFirst()), value >= 0 else { fail(usage) }
        seconds = value
    case "--doctor":
        doctor = true
    case "--record":
        guard !arguments.isEmpty else { fail(usage) }
        recordingFile = URL(fileURLWithPath: arguments.removeFirst())
    case "-h", "--help":
        print(usage)
        exit(0)
    default:
        guard urlString == nil else { fail(usage) }
        urlString = argument
    }
}
guard let urlString, !(doctor && recordingFile != nil) else { fail(usage) }
if let recordingFile, FileManager.default.fileExists(atPath: recordingFile.path) {
    fail("\(recordingFile.path) already exists; name a new file")
}

let endpoint: PrinterEndpoint
do {
    endpoint = try PrinterEndpoint(urlString)
} catch {
    fail(error.localizedDescription)
}

let environment = ProcessInfo.processInfo.environment
let key: String?
switch connector {
case .moonraker: key = apiKey ?? environment["MOONRAKER_API_KEY"]
case .octoPrint:
    key = apiKey ?? environment["OCTOPRINT_API_KEY"]
    if key == nil { fail("OctoPrint needs --api-key or OCTOPRINT_API_KEY") }
default: fail("unknown connector \(connector); use moonraker or octoprint")
}

@Sendable func makeConnection(
    _ connector: ConnectorID, endpoint: PrinterEndpoint, key: String?, transport: any Transport, http: any HTTPClient, reconnect: ReconnectPolicy
) throws -> any PrinterConnection {
    switch connector {
    case .moonraker:
        MoonrakerConnection(configuration: .init(
            endpoint: endpoint,
            apiKey: key,
            client: ClientInfo(name: "pk-probe", version: PrinterKitInfo.version, kind: .other, url: PrinterKitInfo.url),
            reconnect: reconnect
        ), transport: transport, http: http)
    case .octoPrint:
        OctoPrintConnection(configuration: .init(endpoint: endpoint, apiKey: key ?? "", reconnect: reconnect), transport: transport, http: http)
    default:
        throw PrinterError.unsupported("connector \(connector)")
    }
}

let recorder: SessionRecorder?
let connection: any PrinterConnection
do {
    recorder = try recordingFile == nil ? nil : SessionRecorder(connector: connector, endpoint: endpoint)
    connection = try makeConnection(
        connector, endpoint: endpoint, key: key,
        transport: recorder.map { $0 as any Transport } ?? URLSessionWebSocketTransport(),
        http: recorder.map { $0 as any HTTPClient } ?? URLSessionHTTPClient(), reconnect: .never
    )
} catch {
    fail(error.localizedDescription)
}

func show(_ value: Any?) -> String {
    guard let value else { return "-" }
    if let double = value as? Double { return String(format: "%.2f", double) }
    return "\(value)"
}

print("Connecting to \(endpoint.baseURL.absoluteString) (\(connector))…")
do {
    try await connection.connect()
} catch {
    fail("couldn't connect: \(error.localizedDescription)")
}

let identity = await connection.identity
print("""

identity
  connector:    \(identity.connector)
  host:         \(show(identity.host))
  firmware:     \(show(identity.firmware))
  printer:      \(show(identity.printerModel))
  hostname:     \(show(identity.hostname))
capabilities:   \(await connection.capabilities.map(\.rawValue).sorted().joined(separator: ", "))
""")

print("\nSnapshots for \(show(seconds)) s:")
let watcher = Task {
    for await snapshot in await connection.snapshots() {
        let heaters = snapshot.heaters.map { "\($0.name) \(show($0.actual))/\(show($0.target))" }.joined(separator: " · ")
        let position = snapshot.position.map { "\(show($0.x)),\(show($0.y)),\(show($0.z))" } ?? "-"
        print(
            "  firmware \(snapshot.firmware)"
                + " · job \(snapshot.job.map { "\($0.state)" } ?? "-") \(snapshot.job?.file.map { "'\($0)'" } ?? "")"
                + " · progress \(show(snapshot.progress.map { $0 * 100 }))%"
                + " · \(heaters.isEmpty ? "no heaters" : heaters)"
                + " · pos \(position)"
                + " · fans \(snapshot.fans.map { "\($0.name) \(show($0.speed.map { $0 * 100 }))%" }.joined(separator: ", "))"
        )
    }
}
var recording: JSONValue?
if let recorder {
    let day = Date().ISO8601Format(.iso8601.year().month().day())
    do {
        recording = try await recorder.session(
            from: connection, watching: .seconds(seconds),
            source: "Recorded by pk-probe --record on \(day).", description: "A read-only recording of a real host."
        )
    } catch {
        fail("couldn't record: \(error.localizedDescription)")
    }
} else {
    try? await Task.sleep(for: .seconds(seconds))
}
watcher.cancel()
if doctor {
    print("\nPrinter doctor (history and logs, read only)…")
    do {
        let collected = try await LogCollector().collect(from: connection)
        print("  read \(collected.history.count) jobs; \(collected.logs.map { "\($0.name) (\($0.lines.count) lines\($0.isTail ? ", tail" : ""))" }.joined(separator: ", "))")
        report(PrinterDoctor().diagnose(history: collected.history, logs: collected.logs))
    } catch {
        print("  couldn't read: \(error.localizedDescription)")
    }
}
await connection.disconnect()
if let recording, let recordingFile { await write(recording, to: recordingFile) }
print("Done.")

/// Writes the recording once it has played back to the same identity, capabilities and
/// snapshot.
func write(_ recording: JSONValue, to file: URL) async {
    do {
        let session = try RecordedSession(json: recording, name: file.deletingPathExtension().lastPathComponent)
        let connector = session.connector
        let report = await PrinterConformance.runReadOnly(session) { replay, reconnect in
            try makeConnection(connector, endpoint: PrinterEndpoint("http://replay.invalid"), key: "replay", transport: replay, http: replay, reconnect: reconnect)
        }
        guard report.isPassing else { fail("the recording doesn't play back the same, so it wasn't written:\n\(report)") }
        try SessionRecorder.fileData(recording).write(to: file, options: .withoutOverwriting)
        print("\nRecorded to \(file.path)")
    } catch {
        fail("couldn't write the recording: \(error.localizedDescription)")
    }
}

/// The findings as plain text, for the terminal.
func report(_ diagnosis: Diagnosis) {
    func range(_ r: LogRange) -> String { "\(r.file):\(r.lines.lowerBound)\(r.lines.count > 1 ? "-\(r.lines.upperBound)" : "")" }
    func when(_ date: Date?) -> String { date.map { ISO8601DateFormatter().string(from: $0) } ?? "-" }
    print("\nhealth: \(diagnosis.health)")
    for finding in diagnosis.findings {
        print("\n[\(finding.severity)] \(finding.id)")
        switch finding.kind {
        case .jobEnd(let end):
            print("  \(end.file): \(end.state), ended \(when(end.ended)), cause \(end.cause)")
            if let g = end.precedingGlitch { print("  preceded by a glitch: \(g.heater) \(g.from) → \(g.to) °C (target \(g.target), power \(g.power ?? -1))") }
            print("  sensor fault: \(end.isSensorFault)")
        case .heaterGlitches(let g):
            print("  \(g.heater): \(g.drops) drops, \(g.spikes) spikes, \(g.dropsAtFullPower) drops at full power, drops land at ~\(g.typicalLanding ?? 0) °C")
            print("  first \(when(g.first.time)), last \(when(g.last.time))")
            for w in g.worst { print("  \(w.from) → \(w.to) °C (target \(w.target)) at \(w.file):\(w.line)") }
        case .heaterOscillation(let o):
            print("  \(o.heater): \(o.cycles) swings of up to \(String(format: "%.1f", o.amplitude)) °C around \(o.target) over \(Int(o.minutes)) min")
        case .mcuTiming(let m):
            print("  \(m.mcu): timer too close \(m.timerTooClose), lost communication \(m.lostCommunication), timeouts \(m.timeouts), resent \(m.retransmittedBytes) bytes in \(m.retransmitEvents) s, invalid \(m.invalidBytes); shutdowns \(m.shutdownReasons)")
        }
        print("  evidence: \(finding.evidence.prefix(6).map(range).joined(separator: ", "))")
    }
    print("\njobs:")
    for job in diagnosis.jobs { print("  \(when(job.ended)) \(job.file): \(job.cause)\(job.foundInLogs ? "" : " (not in the logs)")") }
    if !diagnosis.concerns.isEmpty { print("preflight concerns: \(diagnosis.concerns)") }
}
