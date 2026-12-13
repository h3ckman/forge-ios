// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import SwiftUI
import ForgeUI
import PrinterDoctor
import PrinterKit

// The printer doctor at every layout class (D-25): a fake printer whose last print Klipper
// stopped after a hotend glitch, the way the Ender's did (forge log, 2026-12-11). The real
// checks run on its made-up log; nothing leaves the preview.

/// A printer whose last job ended from `Extrude below minimum temp` after a hotend glitch,
/// with logs and history to read.
actor PreviewDoctorPrinter: PrinterConnection, LogReading, JobHistory {
    /// Earlier days of log before the made-up print, to make `klippy.log` this many bytes
    /// long (a real printer's is often tens of megabytes); 0 for just the print.
    let klippyBytes: Int
    private var klippy: Data?

    init(klippyBytes: Int = 0) { self.klippyBytes = klippyBytes }

    let identity = PrinterIdentity(connector: ConnectorID("preview-doctor"), printerModel: "Ender-3 Pro", firmware: "Klipper v0.14")
    let capabilities: Set<PrinterCapability> = [.logReading, .jobHistory]
    private(set) var connectionState: ConnectionState = .disconnected
    let currentSnapshot = PrinterSnapshot(
        firmware: .ready,
        heaters: [
            Heater(id: "nozzle", role: .nozzle(0), name: "extruder", actual: 41, target: 0),
            Heater(id: "bed", role: .bed, name: "bed", actual: 30, target: 0),
        ],
        job: PrintJob(state: .cancelled, file: DoctorPreviewData.file, printingTime: DoctorPreviewData.printingTime)
    )

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> { .just(currentSnapshot) }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }

    func history(limit: Int) async throws -> [JobRecord] { DoctorPreviewData.history }

    func logFiles() async throws -> [RemoteFile] {
        [RemoteFile(path: "klippy.log", location: "logs"), RemoteFile(path: "moonraker.log", location: "logs")]
    }

    func readLog(_ path: String, lastBytes: Int?) async throws -> LogText {
        let data = file(path)
        guard let lastBytes, data.count > lastBytes else { return LogText(path: path, text: String(decoding: data, as: UTF8.self), totalBytes: data.count) }
        return LogText(path: path, text: String(decoding: data.suffix(lastBytes), as: UTF8.self), totalBytes: data.count, isTail: true)
    }

    func readLog(_ path: String, bytes: Range<Int>) async throws -> LogText {
        let data = file(path)
        let lower = min(max(0, bytes.lowerBound), data.count), upper = min(max(lower, bytes.upperBound), data.count)
        return LogText(path: path, text: String(decoding: data[lower..<upper], as: UTF8.self), totalBytes: data.count, offset: lower)
    }

    private func file(_ path: String) -> Data {
        guard path == "klippy.log" else { return Data(DoctorPreviewData.moonrakerLog.utf8) }
        if let klippy { return klippy }
        let made = Data((DoctorPreviewData.earlierKlippyLog(bytes: klippyBytes - DoctorPreviewData.klippyLog.utf8.count) + DoctorPreviewData.klippyLog).utf8)
        klippy = made
        return made
    }
}

/// A made-up day in Klipper's and Moonraker's log formats.
enum DoctorPreviewData {
    static let file = "bracket_PLA+.gcode"
    static let printingTime: TimeInterval = 13_290
    /// Klipper's clock anchor: Unix time at monotonic 1000 s.
    static let unixAtStart: Double = 1_796_906_000
    static let samples = 900

    static var exitUnix: Double { unixAtStart + Double(samples) + 10 }

    static let history = [
        JobRecord(id: "000005", file: file, state: .cancelled, started: Date(timeIntervalSince1970: unixAtStart + 10),
                  ended: Date(timeIntervalSince1970: exitUnix), printingTime: printingTime, hostStatus: "cancelled"),
        JobRecord(id: "000004", file: "clip.gcode", state: .complete, started: Date(timeIntervalSince1970: unixAtStart - 7200),
                  ended: Date(timeIntervalSince1970: unixAtStart - 3600), printingTime: 3500, hostStatus: "completed"),
    ]

    static let klippyLog: String = {
        var lines = [
            "===== Config file =====", "[virtual_sdcard]", "path = ~/printer_data/gcodes", "on_error_gcode = CANCEL_PRINT", "=======================",
            "Start printer at Thu Dec 10 10:33:20 2026 (\(unixAtStart) 1000.0)",
            "Starting SD card print (position 0)",
        ]
        // Glitches: drops at full power, one spike, then the drop that ends it.
        let drops: [Int: Double] = [200: 184.6, 330: 179.9, 470: 186.2, 610: 181.0, 700: 188.4, 820: 183.3]
        for i in 0..<samples {
            var temp = 200 + (i % 3 == 0 ? 0.3 : -0.2)
            var power = 0.45
            if let drop = drops[i] { temp = drop; power = 1 }
            if i == 520 { temp = 226.4; power = 0 }
            if i == samples - 1 { temp = 169.8; power = 1 }
            if i == samples - 2 { temp = 197.2 }
            lines.append("Stats \(1010 + i).0: gcodein=0 mcu: mcu_awake=0.110 bytes_retransmit=9 bytes_invalid=0 send_seq=\(1000 + 40 * i) "
                + "heater_bed: target=65 temp=65.0 pwm=0.300 sysload=0.10 extruder: target=200 temp=\(temp) pwm=\(power)")
        }
        lines += [
            "Extrude below minimum temp",
            "See the 'min_extrude_temp' config option for details",
            "Exiting SD card print (position 0)",
        ]
        return lines.joined(separator: "\n") + "\n"
    }()

    /// About `bytes` of the days before the print, as Klipper logs them: a `Stats` line a
    /// second, gcode replies and unknown commands, a config dump at each restart, and the
    /// queue dumps of a shutdown. Its own boot, so the print's clock anchor still holds.
    static func earlierKlippyLog(bytes: Int) -> String {
        guard bytes > 0 else { return "" }
        var out = ""
        out.reserveCapacity(bytes + 4096)
        var clock = 5_000.0, second = 0, seq = 0
        while out.utf8.count < bytes {
            if second % 21_600 == 0 {
                out += "===== Config file =====\n"
                for i in 0..<120 { out += "[gcode_macro MACRO_\(i)]\ngcode =\n  M117 step \(i)\n" }
                out += "=======================\n"
            }
            if second % 9_000 == 4_000 {
                out += "MCU 'mcu' shutdown: Timer too close\nDumping serial stats: bytes_write=1234567 bytes_read=7654321\nDumping send queue 100 messages\n"
                for i in 0..<100 { seq += 1; out += "Sent \(i) \(clock) \(clock + 0.001) 12: seq: 1\(seq % 16), queue_step oid=\(i % 4) interval=1234 count=5 add=-12\n" }
                out += "Dumping receive queue 100 messages\n"
                for i in 0..<100 { out += "Receive: \(i) \(clock) \(clock) 11: seq: 1\(i % 16), stats count=\(i) sum=123456 sumsq=7890\n" }
                out += "Transition to shutdown state: MCU 'mcu' shutdown: Timer too close\n"
            }
            if second % 37 == 0 { out += "echo: G1 X\(second % 220) Y\(second % 220) F6000\n" }
            if second % 113 == 0 { out += "Unknown command:\"M900\"\n" }
            out += "Stats \(clock): gcodein=0 mcu: mcu_awake=0.012 mcu_task_avg=0.000012 mcu_task_stddev=0.000011 bytes_write=\(second * 40) bytes_read=\(second * 90) "
                + "bytes_retransmit=9 bytes_invalid=0 send_seq=\(second * 4) receive_seq=\(second * 4) retransmit_seq=2 srtt=0.001 rttvar=0.000 rto=0.025 "
                + "ready_bytes=0 upcoming_bytes=0 freq=72000123 heater_bed: target=0 temp=24.1 pwm=0.000 sysload=0.12 cputime=\(second / 10) memavail=812345 "
                + "print_time=\(clock) buffer_time=0.000 print_stall=0 extruder: target=0 temp=24.6 pwm=0.000\n"
            clock += 1
            second += 1
        }
        return out
    }

    static let moonrakerLog = """
        2026-12-10 05:33:30,100 [klippy_apis.py:start_print()] - Requesting Job Start, filename = \(file)
        2026-12-10 05:33:30,180 [job_state.py:_send_job_event()] - Job Started: \(file)
        2026-12-10 05:34:30,000 [klippy_connection.py:wait()] - Request 'gcode/script' pending: 60.00 seconds

        """
}

extension PrinterStore {
    /// A store showing the doctor's preview printer, once the checks have run.
    static func doctorPreview(klippyBytes: Int = 0) async -> PrinterStore {
        let store = PrinterStore()
        store.attach(PreviewDoctorPrinter(klippyBytes: klippyBytes), address: "printer.local")
        for _ in 0..<(klippyBytes > 0 ? 6_000 : 200) where store.doctor.phase != .ready {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return store
    }
}

private struct DoctorPreview: View {
    enum Screen { case dashboard, health, log }
    let screen: Screen
    let layout: WorkspaceLayout
    @State private var store: PrinterStore?

    var body: some View {
        NavigationStack {
            if let store {
                switch screen {
                case .dashboard: PrinterDashboard(store: store).navigationTitle("Printer")
                case .health: PrinterHealthView(store: store)
                case .log: LogViewer(doctor: store.doctor, highlight: store.doctor.diagnosis?.findings.first?.evidence.first)
                }
            }
        }
        .environment(\.workspaceLayout, layout)
        .task { store = await PrinterStore.doctorPreview() }
    }
}

/// `-doctor.previewKlippyMB 80` at launch shows the doctor's preview printer with a
/// `klippy.log` that long, to try the log viewer on a real printer's log size. Only the
/// launch argument counts, not a saved default: one left behind on a simulator would
/// replace the selected printer on every launch and in every test that shows `RootView`.
@MainActor enum DoctorPreviewLaunch {
    static func apply(to store: PrinterStore) {
        let megabytes = megabytes(in: ProcessInfo.processInfo.arguments)
        guard megabytes > 0 else { return }
        store.attach(PreviewDoctorPrinter(klippyBytes: megabytes * 1_000_000), address: "printer.local")
    }

    static func megabytes(in arguments: [String]) -> Int {
        guard let flag = arguments.firstIndex(of: "-doctor.previewKlippyMB"), flag + 1 < arguments.endIndex else { return 0 }
        return Int(arguments[flag + 1]) ?? 0
    }
}

#Preview("Doctor · dashboard · compact") { DoctorPreview(screen: .dashboard, layout: .compact) }
#Preview("Doctor · dashboard · medium") { DoctorPreview(screen: .dashboard, layout: .medium) }
#Preview("Doctor · dashboard · expanded") { DoctorPreview(screen: .dashboard, layout: .expanded) }
#Preview("Doctor · dashboard · large") { DoctorPreview(screen: .dashboard, layout: .large) }
#Preview("Doctor · dashboard · AX text") { DoctorPreview(screen: .dashboard, layout: .compact).dynamicTypeSize(.accessibility3) }
#Preview("Doctor · health · compact") { DoctorPreview(screen: .health, layout: .compact) }
#Preview("Doctor · health · expanded") { DoctorPreview(screen: .health, layout: .expanded) }
#Preview("Doctor · log · compact") { DoctorPreview(screen: .log, layout: .compact) }
#Preview("Doctor · log · expanded") { DoctorPreview(screen: .log, layout: .expanded) }
#endif
