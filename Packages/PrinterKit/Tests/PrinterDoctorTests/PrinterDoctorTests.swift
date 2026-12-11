// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
import PrinterKit
@testable import PrinterDoctor

// MARK: - Fixtures

enum Fixture {
    static func url(_ path: String) throws -> URL {
        try #require(Bundle.module.url(forResource: "Fixtures/" + path, withExtension: nil), "missing fixture \(path)")
    }

    static func log(_ path: String) throws -> LogDocument {
        let url = try url(path)
        let source = try #require(LogSource(fileName: url.lastPathComponent))
        return LogDocument(source: source, name: url.lastPathComponent, text: try String(contentsOf: url, encoding: .utf8))
    }

    static func history(_ path: String) throws -> [JobRecord] {
        let json = try JSONValue(parsing: Data(contentsOf: url(path)))
        return (json["result"]?["jobs"]?.arrayValue ?? []).compactMap { JobRecord(moonraker: $0) }
    }

    /// The Ender's day: a completed print, two cancels, the min_extrude_temp stop.
    static func ender() throws -> (history: [JobRecord], logs: [LogDocument]) {
        (try history("ender-min-extrude/history.json"),
         [try log("ender-min-extrude/klippy.log"), try log("ender-min-extrude/moonraker.log")])
    }
}

// MARK: - The Ender's interrupted print

@Suite("Printer doctor on the Ender's logs")
struct EnderTests {
    let diagnosis: Diagnosis

    init() throws {
        let (history, logs) = try Fixture.ender()
        diagnosis = PrinterDoctor(hostTimeZone: TimeZone(identifier: "UTC")!).diagnose(history: history, logs: logs)
    }

    @Test("The 221-minute print ended from Klipper's min_extrude_temp error, run through on_error_gcode")
    func jobEndCause() throws {
        let last = try #require(diagnosis.lastJob)
        #expect(last.file == "part_1d_H_right_upper.gcode")
        #expect(last.state == .cancelled)
        #expect(last.foundInLogs)
        guard case .klipperError(let message, let kind, let onError) = last.cause else {
            Issue.record("expected a Klipper error, got \(last.cause)")
            return
        }
        #expect(message.hasPrefix("Extrude below minimum temp"))
        #expect(kind == .minExtrudeTemp)
        #expect(onError == "CANCEL_PRINT")
        #expect(last.endedBadly)
    }

    @Test("A hotend glitch at full power came just before: a sensor fault, not a cold nozzle")
    func sensorFault() throws {
        let last = try #require(diagnosis.lastJob)
        let glitch = try #require(last.precedingGlitch)
        #expect(glitch.heater == "extruder")
        #expect(glitch.role == .nozzle(0))
        #expect(glitch.from == 197.2)
        #expect(glitch.to == 169.8)
        #expect(glitch.target == 200)
        #expect(glitch.power == 1)
        #expect(last.isSensorFault)
        #expect(diagnosis.concerns.contains(.lastJobEndedBySensorFault(.nozzle(0))))
    }

    @Test("Its evidence points at the error lines, the glitch and the exit")
    func jobEvidence() throws {
        let finding = try #require(diagnosis.findings.first { if case .jobEnd = $0.kind { true } else { false } })
        #expect(finding.severity == .problem)
        let klippy = try Fixture.log("ender-min-extrude/klippy.log")
        let first = try #require(finding.evidence.first)
        #expect(first.source == .klipper)
        #expect(klippy.lines(in: first.lines).first == "Extrude below minimum temp")
        #expect(finding.evidence.contains { klippy.line($0.lines.lowerBound)?.hasPrefix("Exiting SD card print") == true })
        #expect(finding.evidence.contains { $0.lines.lowerBound == 337 })
    }

    @Test("The two earlier cancels were requests, matched across Moonraker's local clock")
    func userCancels() throws {
        let cancels = diagnosis.jobs.filter { if case .userCancel = $0.cause { true } else { false } }
        #expect(cancels.count == 2)
        let times = cancels.compactMap { if case .userCancel(let at) = $0.cause { at?.timeIntervalSince1970 } else { nil } }
        // 07:47:44,476 and 07:25:23,563 local (UTC−5).
        #expect(times.contains { abs($0 - 1796906864.476) < 0.01 })
        #expect(times.contains { abs($0 - 1796905523.563) < 0.01 })
    }

    @Test("The completed print is found in the log; the one before the log starts isn't")
    func completed() throws {
        let completed = diagnosis.jobs.filter { $0.cause == .completed }
        #expect(completed.count == 2)
        #expect(completed.filter(\.foundInLogs).count == 1)
        #expect(diagnosis.jobs.first?.cause == .inProgress)
    }

    @Test("Glitches on the hotend only: counted, at full power, landing in one band")
    func glitches() throws {
        let summaries = diagnosis.findings.compactMap { if case .heaterGlitches(let g) = $0.kind { g } else { nil } }
        #expect(summaries.map(\.heater) == ["extruder"])
        let hotend = try #require(summaries.first)
        #expect(hotend.drops == 11)
        #expect(hotend.spikes == 3)
        #expect(hotend.dropsAtFullPower == 11)
        #expect(hotend.worst.first?.from == 206)
        #expect(hotend.worst.first?.to == 164.6)
        #expect(hotend.worst.count == 5)
        let landing = try #require(hotend.typicalLanding)
        #expect((180...190).contains(landing))
        #expect(diagnosis.findings.first { $0.id == "heater-glitches:extruder" }?.severity == .problem)
        #expect(diagnosis.concerns.contains(.sensorGlitching(.nozzle(0), count: 14)))
    }

    @Test("No MCU finding: start-up counters after Klipper's restart aren't trouble")
    func noMCUTrouble() {
        #expect(!diagnosis.findings.contains { if case .mcuTiming = $0.kind { true } else { false } })
        #expect(!diagnosis.concerns.contains(.connectionUnstable))
    }

    @Test("Health is the worst finding")
    func health() {
        #expect(diagnosis.health == .problem)
        #expect(diagnosis.findings.first?.severity == .problem)
        #expect(diagnosis.findings.map(\.severity) == diagnosis.findings.map(\.severity).sorted(by: >))
    }

    @Test("The same logs give the same findings")
    func deterministic() throws {
        let (history, logs) = try Fixture.ender()
        let again = PrinterDoctor(hostTimeZone: TimeZone(identifier: "UTC")!).diagnose(history: history, logs: logs, at: diagnosis.generatedAt)
        #expect(again == diagnosis)
    }

    @Test("Klipper's clock anchor maps the error to the history's end time")
    func clockAnchor() throws {
        let log = KlipperLog(try Fixture.log("ender-min-extrude/klippy.log"))
        let exit = try #require(log.prints.last { $0.message != nil }?.exitLine)
        let unix = try #require(log.unixTime(at: exit))
        #expect(abs(unix - 1796920360.72) < 5)
        #expect(log.onErrorGCode == "CANCEL_PRINT")
    }
}

// MARK: - MCU

@Suite("MCU timing")
struct MCUTests {
    @Test("Resends mid-print, a lost link, then Timer too close after a restart")
    func faults() throws {
        let log = KlipperLog(try Fixture.log("mcu-faults/klippy.log"))
        let result = MCUCheck().run(on: log)
        let mcu = try #require(result.timing.first)
        #expect(result.timing.count == 1)
        #expect(mcu.mcu == "mcu")
        #expect(mcu.retransmitEvents == 6)
        #expect(mcu.retransmittedBytes == 54)
        #expect(mcu.timeouts == 1)
        #expect(mcu.lostCommunication == 1)
        #expect(mcu.timerTooClose == 1)
        #expect(mcu.shutdownReasons == ["Timer too close"])
        #expect(MCUCheck.severity(mcu) == .problem)
    }

    @Test("Each print knows the shutdown that ended it")
    func shutdownsEndPrints() throws {
        let log = KlipperLog(try Fixture.log("mcu-faults/klippy.log"))
        #expect(log.prints.count == 2)
        #expect(log.prints[0].shutdown?.reason == "Lost communication with MCU 'mcu'")
        #expect(log.prints[1].shutdown?.reason == "MCU 'mcu' shutdown: Timer too close")
    }

    @Test("A history job ended by a shutdown says so, and the finding is a problem")
    func jobShutdown() throws {
        let log = try Fixture.log("mcu-faults/klippy.log")
        let job = JobRecord(id: "1", file: "part.gcode", state: .error,
                            started: Date(timeIntervalSince1970: 1799056800 - 1000 + 1009), ended: Date(timeIntervalSince1970: 1799056800 - 1000 + 1048),
                            hostStatus: "klippy_shutdown")
        let diagnosis = PrinterDoctor().diagnose(history: [job], logs: [log])
        #expect(diagnosis.lastJob?.cause == .shutdown(reason: "Lost communication with MCU 'mcu'"))
        #expect(diagnosis.lastJob?.foundInLogs == true)
        #expect(diagnosis.findings.contains { $0.id == "mcu:mcu" && $0.severity == .problem })
        #expect(diagnosis.concerns.contains(.connectionUnstable))
    }

    @Test("A few resends are worth watching, not a problem")
    func resendsAreWatch() {
        let timing = MCUTiming(mcu: "mcu", timerTooClose: 0, lostCommunication: 0, timeouts: 0, shutdownReasons: [],
                               retransmittedBytes: 90, retransmitEvents: 6, invalidBytes: 0)
        #expect(MCUCheck.severity(timing) == .watch)
        var quiet = timing
        quiet.retransmitEvents = 2
        #expect(MCUCheck.severity(quiet) == .ok)
    }
}

// MARK: - Heater rules

@Suite("Heater checks")
struct HeaterTests {
    /// A `Stats` log for one hotend: `temps[i]` at second `i`, with `target`.
    static func log(_ temps: [Double], target: Double = 200, targets: [Double]? = nil, power: Double = 0.5) -> KlipperLog {
        let lines = temps.enumerated().map { i, t in
            "Stats \(1000 + i).0: gcodein=0 mcu: bytes_retransmit=0 bytes_invalid=0 send_seq=\(i) extruder: target=\(targets?[i] ?? target) temp=\(t) pwm=\(power)"
        }
        return KlipperLog(LogDocument(source: .klipper, name: "klippy.log", lines: lines))
    }

    @Test("A drop and its recovery are one glitch")
    func dropAndRecovery() {
        var temps = Array(repeating: 200.0, count: 60)
        temps[40] = 178
        let glitches = HeaterCheck().glitches(in: Self.log(temps))
        #expect(glitches.count == 1)
        #expect(glitches.first?.isDrop == true)
        #expect(glitches.first?.change == -22)
        #expect(glitches.first?.line == 41)
    }

    @Test("A spike up and back is one spike")
    func spike() {
        var temps = Array(repeating: 200.0, count: 60)
        temps[45] = 230
        let summary = HeaterCheck.summarize(HeaterCheck().glitches(in: Self.log(temps)))
        #expect(summary.first?.spikes == 1)
        #expect(summary.first?.drops == 0)
    }

    @Test("Nothing counts while the target is new or the reading is far from it")
    func heatUp() {
        // The target was set 10 s ago and the reading jumps on the way up.
        var temps = (0..<60).map { 25 + Double($0) * 3 }
        temps[8] += 15
        #expect(HeaterCheck().glitches(in: Self.log(temps)).isEmpty)
        // A target change between readings isn't a glitch either.
        let targets = (0..<60).map { $0 < 40 ? 200.0 : 0.0 }
        var cooling = Array(repeating: 200.0, count: 60)
        for i in 40..<60 { cooling[i] = 180 }
        #expect(HeaterCheck().glitches(in: Self.log(cooling, targets: targets)).isEmpty)
    }

    @Test("Small noise is no glitch")
    func noise() {
        let temps = (0..<120).map { 200 + ($0 % 2 == 0 ? 0.8 : -0.8) }
        #expect(HeaterCheck().glitches(in: Self.log(temps)).isEmpty)
        #expect(HeaterCheck().oscillations(in: Self.log(temps), glitches: []).isEmpty)
    }

    @Test("Swings of ±6 °C every minute are an oscillation")
    func oscillation() throws {
        let temps = (0..<900).map { 200 + 6 * sin(Double($0) * 2 * .pi / 60) }
        let swings = HeaterCheck().oscillations(in: Self.log(temps), glitches: [])
        let swing = try #require(swings.first)
        #expect(swing.heater == "extruder")
        #expect(swing.cycles >= 13)
        #expect(swing.amplitude > 5.9)
        #expect(swing.minutes >= 14)
    }

    @Test("Klipper's heater names become roles")
    func roles() {
        #expect(HeaterCheck.role("extruder") == .nozzle(0))
        #expect(HeaterCheck.role("extruder1") == .nozzle(1))
        #expect(HeaterCheck.role("heater_bed") == .bed)
        #expect(HeaterCheck.role("chamber") == .chamber)
        #expect(HeaterCheck.role("dryer") == .other("dryer"))
    }
}

// MARK: - Parsing

@Suite("Log parsing")
struct ParsingTests {
    @Test("A Stats line splits into its objects")
    func stats() throws {
        let line = "Stats 56956.6: gcodein=0 mcu: mcu_awake=0.119 bytes_retransmit=9 heater_bed: target=65 temp=65.0 pwm=0.292 raspberry_pi: temp=48.5 print_time=56070.79 extruder: target=200 temp=199.8 pwm=1.000 sysload=0.00"
        let stats = try #require(KlipperLog.parseStats(line, number: 7))
        #expect(stats.time == 56956.6)
        #expect(stats.sections["extruder"] == ["target": 200, "temp": 199.8, "pwm": 1, "sysload": 0])
        #expect(stats.sections["heater_bed"]?["target"] == 65)
        #expect(stats.sections["mcu"]?["bytes_retransmit"] == 9)
        #expect(stats.sections[""]?["gcodein"] == 0)
    }

    @Test("Start printer gives the clock anchor")
    func anchor() throws {
        let anchor = try #require(KlipperLog.parseStart("Start printer at Thu Dec 10 20:09:49 2026 (1796951389.2 88005.5)"))
        #expect(anchor.unix == 1796951389.2)
        #expect(anchor.monotonic == 88005.5)
    }

    @Test("Moonraker's local timestamps, read as UTC")
    func moonrakerTime() throws {
        let time = try #require(MoonrakerLog.naiveTime("2026-12-10 07:24:30,664 [klippy_apis.py:start_print()] - Requesting Job Start"))
        #expect(abs(time - 1796887470.664) < 0.001)
        #expect(MoonrakerLog.naiveTime("Traceback (most recent call last):") == nil)
        #expect(MoonrakerLog.daysFromCivil(year: 1970, month: 1, day: 1) == 0)
        #expect(MoonrakerLog.daysFromCivil(year: 2000, month: 3, day: 1) == 11017)
    }

    @Test("Moonraker's events, and its zone from job starts")
    func moonrakerEvents() throws {
        let (history, logs) = try Fixture.ender()
        let log = MoonrakerLog(logs[1])
        #expect(log.entries.filter { $0.event == .cancelRequested }.count == 2)
        #expect(log.entries.contains { $0.event == .jobStarted(file: "part_2_e.gcode") })
        #expect(PrinterDoctor().moonrakerOffset([log], history: history) == -18_000.0)
    }

    @Test("A tail drops its cut first line")
    func tail() {
        let document = LogDocument(source: .klipper, name: "klippy.log", text: "ats 1.0: cut\nStats 2.0: whole\nend\n", isTail: true)
        #expect(document.lines == ["Stats 2.0: whole", "end"])
        #expect(LogDocument(source: .klipper, name: "klippy.log", text: "a\r\nb").lines == ["a", "b"])
    }

    @Test("Levels, for the log viewer's filter")
    func levels() {
        #expect(LogLevel.of("Stats 1.0: gcodein=0", source: .klipper) == .stats)
        #expect(LogLevel.of("Extrude below minimum temp", source: .klipper) == .error)
        #expect(LogLevel.of("Transition to shutdown state: Lost communication with MCU 'mcu'", source: .klipper) == .error)
        #expect(LogLevel.of("Unknown command:\"M900\"", source: .klipper) == .warning)
        #expect(LogLevel.of("Starting SD card print (position 0)", source: .klipper) == .info)
        #expect(LogLevel.of("2026-12-10 07:26:23,563 [klippy_connection.py:wait()] - Request 'pause_resume/cancel' pending: 60.00 seconds", source: .moonraker) == .warning)
        #expect(LogLevel.of("PermissionError: [Errno 13] Permission denied: '/dev/vcio'", source: .moonraker) == .error)
        #expect(LogLevel.of("2026-12-10 07:24:31,861 [job_state.py:_send_job_event()] - Job Started: a.gcode", source: .moonraker) == .info)
    }

    @Test("Log file names say whose log it is")
    func sources() {
        #expect(LogSource(fileName: "klippy.log") == .klipper)
        #expect(LogSource(fileName: "logs/klippy.log.2026-12-09") == .klipper)
        #expect(LogSource(fileName: "moonraker.log.1") == .moonraker)
        #expect(LogSource(fileName: "crowsnest.log") == nil)
    }

    @Test("Klipper's error messages by kind")
    func errorKinds() {
        #expect(KlipperErrorKind(message: "Extrude below minimum temp\nSee the 'min_extrude_temp' config option for details") == .minExtrudeTemp)
        #expect(KlipperErrorKind(message: "Heater extruder not heating at expected rate") == .heaterNotHeating)
        #expect(KlipperErrorKind(message: "MCU 'mcu' shutdown: ADC out of range") == .sensorOutOfRange)
        #expect(KlipperErrorKind(message: "Move out of range: 0.000 250.000 0.300 [12.000]") == .moveOutOfRange)
        #expect(KlipperErrorKind(message: "Something else") == .other)
    }
}

// MARK: - Privacy and the AI seam

@Suite("Anonymizer and deep-analysis requests")
struct PrivacyTests {
    @Test("Addresses, host names, serial ids and home folders go; times and numbers stay")
    func anonymize() {
        let a = Anonymizer()
        #expect(a.anonymize("101 GET /websocket (192.0.2.23 via 127.0.0.1)") == "101 GET /websocket (<ip> via <ip>)")
        #expect(a.anonymize("Trusted Connection Detected, IP: 2001:db8:6f34:1:446:1547:22df:c9f1") == "Trusted Connection Detected, IP: <ip>")
        #expect(a.anonymize("link fe80::1ff:fe23:4567:890a up") == "link <ip> up")
        #expect(a.anonymize("User Agent: Forge/1, Host Name: printer.local") == "User Agent: Forge/1, Host Name: <host>")
        #expect(a.anonymize("serial = /dev/serial/by-id/usb-Klipper_stm32f103xe_0000-if00") == "serial = /dev/serial/by-id/<serial>")
        #expect(a.anonymize("  serial_number: 0123abcd4567ef89") == "  serial_number: <serial>")
        #expect(a.anonymize("Args: ['/home/pi/klipper/klippy/klippy.py']") == "Args: ['/home/<user>/klipper/klippy/klippy.py']")
        let kept = "2026-12-10 07:24:30,664 Stats 56956.6: extruder: target=200 temp=199.8 v0.14.0-11-g716ec7c2d"
        #expect(a.anonymize(kept) == kept)
    }

    @Test("The committed fixtures are already anonymized")
    func fixturesAreClean() throws {
        let a = Anonymizer()
        for path in ["ender-min-extrude/klippy.log", "ender-min-extrude/moonraker.log", "mcu-faults/klippy.log"] {
            let document = try Fixture.log(path)
            for (index, line) in document.lines.enumerated() {
                #expect(a.anonymize(line) == line, "\(path):\(index + 1) isn't anonymized")
            }
        }
    }

    @Test("A deep-analysis request carries the findings and anonymized lines around the evidence, not the log")
    func request() throws {
        let (history, logs) = try Fixture.ender()
        let diagnosis = PrinterDoctor(hostTimeZone: TimeZone(identifier: "UTC")!).diagnose(history: history, logs: logs)
        let request = DeepAnalysisRequest(question: "Why did it stop?", diagnosis: diagnosis, logs: logs, context: 3, maximumLines: 60)
        #expect(request.findings == diagnosis.findings)
        #expect(!request.excerpts.isEmpty)
        #expect(request.excerpts.reduce(0) { $0 + $1.text.count } <= 60)
        #expect(request.excerpts.first?.text.contains("Extrude below minimum temp") == true)
        for excerpt in request.excerpts {
            #expect(excerpt.text.count == excerpt.lines.count)
        }
    }
}

// MARK: - Collecting

/// A host with logs and history and nothing else.
actor FakeHost: PrinterConnection, LogReading, JobHistory {
    var identity: PrinterIdentity { PrinterIdentity(connector: .moonraker) }
    var capabilities: Set<PrinterCapability> { [.logReading, .jobHistory] }
    var connectionState: ConnectionState { .connected }
    var currentSnapshot: PrinterSnapshot { PrinterSnapshot() }
    let files: [String: String]
    private(set) var reads: [(String, Int?)] = []

    init(files: [String: String]) { self.files = files }

    func connect() async throws {}
    func disconnect() async {}
    func snapshots() -> AsyncStream<PrinterSnapshot> { AsyncStream { $0.finish() } }
    func events() -> AsyncStream<PrinterEvent> { AsyncStream { $0.finish() } }

    func history(limit: Int) async throws -> [JobRecord] { [JobRecord(id: "1", file: "a.gcode", state: .complete)] }

    func logFiles() async throws -> [RemoteFile] {
        files.keys.map { RemoteFile(path: $0, location: "logs", size: files[$0]?.utf8.count) }
    }

    func readLog(_ path: String, lastBytes: Int?) async throws -> LogText {
        reads.append((path, lastBytes))
        let text = files[path] ?? ""
        guard let lastBytes, text.utf8.count > lastBytes else { return LogText(path: path, text: text, totalBytes: text.utf8.count) }
        return LogText(path: path, text: String(decoding: Array(text.utf8).suffix(lastBytes), as: UTF8.self), totalBytes: text.utf8.count, isTail: true)
    }
}

@Suite("Log collector")
struct CollectorTests {
    @Test("Reads the current log and, within the budget, the newest rotated one; history too")
    func budget() async throws {
        let host = FakeHost(files: [
            "klippy.log": "Stats 1.0: a\n",
            "klippy.log.2026-12-09": String(repeating: "Stats 0.5: old line\n", count: 100),
            "klippy.log.2026-12-08": "older\n",
            "moonraker.log": "2026-12-10 07:24:30,664 [x.py:y()] - Job Started: a.gcode\n",
            "crowsnest.log": "not ours\n",
        ])
        var collector = LogCollector()
        collector.budget = [.klipper: 200, .moonraker: 10_000]
        let collected = try await collector.collect(from: host)
        #expect(collected.history.count == 1)
        #expect(collected.logs.map(\.name) == ["klippy.log", "klippy.log.2026-12-09", "moonraker.log"])
        let rotated = try #require(collected.logs.first { $0.name == "klippy.log.2026-12-09" })
        #expect(rotated.isTail)
        #expect(rotated.lines.allSatisfy { $0 == "Stats 0.5: old line" })
        let reads = await host.reads
        #expect(reads.first { $0.0 == "klippy.log.2026-12-09" }?.1 == 200 - "Stats 1.0: a\n".utf8.count)
    }
}
