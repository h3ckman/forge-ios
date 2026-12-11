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
        LogText(path: path, text: path == "klippy.log" ? DoctorPreviewData.klippyLog : DoctorPreviewData.moonrakerLog)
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

    static let moonrakerLog = """
        2026-12-10 05:33:30,100 [klippy_apis.py:start_print()] - Requesting Job Start, filename = \(file)
        2026-12-10 05:33:30,180 [job_state.py:_send_job_event()] - Job Started: \(file)
        2026-12-10 05:34:30,000 [klippy_connection.py:wait()] - Request 'gcode/script' pending: 60.00 seconds

        """
}

extension PrinterStore {
    /// A store showing the doctor's preview printer, once the checks have run.
    static func doctorPreview() async -> PrinterStore {
        let store = PrinterStore()
        store.attach(PreviewDoctorPrinter(), address: "printer.local")
        for _ in 0..<200 where store.doctor.phase != .ready {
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
