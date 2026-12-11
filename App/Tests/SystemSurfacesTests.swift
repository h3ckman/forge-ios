// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import LiveActivityShared
import PrinterDoctor
import PrinterKit
@testable import Forge

// Notifications, the Live Activity and the intents (forge-ios#46): what each says and when,
// driven by snapshots, with ActivityKit and UserNotifications replaced by recorders.

private func snap(_ state: JobState, file: String? = "benchy.gcode", progress: Double? = 0.5, layer: Int? = 10,
                  timeLeft: TimeInterval? = 3_600, message: String? = nil, nozzle: Double = 214.6) -> PrinterSnapshot {
    PrinterSnapshot(
        firmware: .ready,
        heaters: [Heater(id: "e", role: .nozzle(0), name: "extruder", actual: nozzle, target: 215),
                  Heater(id: "b", role: .bed, name: "heater_bed", actual: 60, target: 60)],
        job: PrintJob(state: state, file: file, printingTime: 1_200, timeLeft: timeLeft, layer: layer, layerCount: 100, message: message),
        progress: progress)
}

/// Records what the controller asks of ActivityKit.
@MainActor
final class RecordingActivityHost: PrintActivityHost {
    enum Call: Equatable {
        case request(PrintActivityInfo, PrintActivityState.Phase)
        case update(PrintActivityState)
        case end(PrintActivityState?, immediately: Bool)
    }

    var relay: (any PrintActivityPushRelay)?
    var isEnabled = true
    var running: [PrintActivityInfo: String] = [:]
    private(set) var calls: [Call] = []
    private var next = 0

    func existing(_ info: PrintActivityInfo) -> String? { running[info] }

    func request(_ info: PrintActivityInfo, state: PrintActivityState, staleDate: Date?) -> String? {
        next += 1
        calls.append(.request(info, state.phase))
        running[info] = "\(next)"
        return "\(next)"
    }

    func update(_ id: String, state: PrintActivityState, staleDate: Date?) { calls.append(.update(state)) }

    func end(_ id: String, state: PrintActivityState?, dismissAfter: Date?) {
        calls.append(.end(state, immediately: dismissAfter == nil))
        running = running.filter { $0.value != id }
    }

    var phases: [PrintActivityState.Phase] {
        calls.compactMap {
            switch $0 {
            case .request(_, let p): p
            case .update(let s): s.phase
            case .end(let s, _): s?.phase
            }
        }
    }
}

@Suite("Live Activity") @MainActor struct PrintActivityTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("The state comes from the snapshot")
    func stateFromSnapshot() throws {
        let state = try #require(PrintActivityController.state(snapshot: snap(.printing), connected: true, now: now))
        #expect(state.phase == .printing && state.progress == 0.5 && state.layer == 10 && state.layerCount == 100)
        #expect(state.endsAt == now.timeIntervalSince1970 + 3_600 && !state.endIsEstimate)
        #expect(state.nozzle == .init(actual: 214.6, target: 215) && state.bed == .init(actual: 60, target: 60))
        #expect(state.message == nil)

        let estimated = try #require(PrintActivityController.state(snapshot: snap(.printing, timeLeft: nil), connected: true, now: now))
        #expect(estimated.endIsEstimate && estimated.endsAt == now.timeIntervalSince1970 + 1_200)

        let paused = try #require(PrintActivityController.state(snapshot: snap(.paused, message: "Filament runout"), connected: true, now: now))
        #expect(paused.phase == .paused && paused.endsAt == nil && paused.message == "Filament runout")

        #expect(PrintActivityController.state(snapshot: snap(.printing), connected: false, now: now)?.phase == .offline)
        #expect(PrintActivityController.state(snapshot: snap(.idle), connected: true, now: now) == nil)
        #expect(PrintActivityController.state(snapshot: PrinterSnapshot(), connected: true, now: now) == nil)
    }

    @Test("Starts with a job, updates only on noticeable change, ends when finished")
    func lifecycle() {
        let host = RecordingActivityHost()
        let controller = PrintActivityController(host: host)
        controller.update(snapshot: snap(.idle), connected: true, printerName: "Ender", now: now)
        #expect(host.calls.isEmpty)
        controller.update(snapshot: snap(.printing), connected: true, printerName: "Ender", now: now)
        #expect(host.calls == [.request(PrintActivityInfo(printerName: "Ender", file: "benchy.gcode"), .printing)])
        controller.update(snapshot: snap(.printing, progress: 0.503, nozzle: 214.8), connected: true, printerName: "Ender", now: now)
        #expect(host.calls.count == 1)
        controller.update(snapshot: snap(.printing, progress: 0.52, layer: 11), connected: true, printerName: "Ender", now: now)
        #expect(host.calls.count == 2)
        controller.update(snapshot: snap(.complete, progress: 1, layer: 100), connected: true, printerName: "Ender", now: now)
        #expect(host.phases.last == .finished)
        #expect(host.calls.last.map { if case .end(_, false) = $0 { true } else { false } } == true)
        #expect(!controller.isActive)
    }

    @Test("A failed print waits for the doctor's finding before it ends")
    func failedWaitsForFinding() {
        let host = RecordingActivityHost()
        let controller = PrintActivityController(host: host)
        controller.update(snapshot: snap(.printing), connected: true, printerName: "Ender", now: now)
        controller.update(snapshot: snap(.error, message: "Heater extruder not heating"), connected: true, printerName: "Ender", now: now)
        #expect(controller.isActive && host.phases.last == .failed)
        controller.finish(message: "The thermistor wiring is the likely cause.")
        guard case .end(let state, false)? = host.calls.last else { Issue.record("not ended"); return }
        #expect(state?.message == "The thermistor wiring is the likely cause.")
    }

    @Test("Losing the printer shows offline; another job replaces the activity")
    func offlineAndReplacement() {
        let host = RecordingActivityHost()
        let controller = PrintActivityController(host: host)
        controller.update(snapshot: snap(.printing), connected: true, printerName: "Ender", now: now)
        controller.lostConnection()
        #expect(host.phases.last == .offline)
        controller.lostConnection()
        #expect(host.calls.count == 2)
        controller.update(snapshot: snap(.printing, file: "gear.gcode", layer: 1), connected: true, printerName: "Ender", now: now)
        #expect(host.calls.suffix(2) == [
            .end(PrintActivityController.state(snapshot: snap(.printing), connected: false, now: now), immediately: true),
            .request(PrintActivityInfo(printerName: "Ender", file: "gear.gcode"), .printing),
        ])
    }

    @Test("A running activity from before a relaunch is adopted, not doubled")
    func adoptsExisting() {
        let host = RecordingActivityHost()
        host.running[PrintActivityInfo(printerName: "Ender", file: "benchy.gcode")] = "old"
        let controller = PrintActivityController(host: host)
        controller.update(snapshot: snap(.printing), connected: true, printerName: "Ender", now: now)
        #expect(host.calls.count == 1)
        guard case .update? = host.calls.first else { Issue.record("expected an update"); return }
    }

    @Test("Nothing starts when Live Activities are off")
    func disabled() {
        let host = RecordingActivityHost()
        host.isEnabled = false
        let controller = PrintActivityController(host: host)
        controller.update(snapshot: snap(.printing), connected: true, printerName: "Ender", now: now)
        #expect(host.calls.isEmpty && !controller.isActive)
    }

    @Test("Stale a quarter of an hour after the expected end")
    func staleDate() {
        let state = PrintActivityState(phase: .printing, endsAt: now.timeIntervalSince1970 + 600)
        #expect(PrintActivityController.staleDate(state, now: now) == now.addingTimeInterval(600 + 900))
        #expect(PrintActivityController.staleDate(PrintActivityState(phase: .paused), now: now) == nil)
    }
}

@Suite("Print notifications") @MainActor struct PrintNotificationTests {
    @Test("Each event's words")
    func notices() throws {
        let finished = try #require(PrintNotice(.finished(file: "parts/benchy.gcode", printingTime: 5_400), printer: "Ender"))
        #expect(finished.kind == .finished && finished.body.contains("benchy.gcode") && finished.body.contains("Ender"))
        #expect(!finished.kind.isTimeSensitive)

        let failed = try #require(PrintNotice(.failed(file: "benchy.gcode", message: "Heater fault"), printer: "Ender"))
        #expect(failed.kind == .failed && failed.body.contains("Heater fault") && failed.kind.isTimeSensitive)
        let diagnosed = try #require(PrintNotice(.failed(file: "benchy.gcode", message: "Heater fault"), printer: "Ender", finding: "The doctor says so."))
        #expect(diagnosed.body == "The doctor says so.")

        #expect(PrintNotice(.cancelled(file: nil, message: nil), printer: "Ender")?.kind == .cancelled)
        #expect(PrintNotice(.paused(file: "a.gcode", message: "Filament runout"), printer: "Ender")?.body.contains("Filament runout") == true)
        #expect(PrintNotice(.firstLayerDone(file: "a.gcode"), printer: "Ender")?.kind == .firstLayer)
        #expect(PrintNotice(.started(file: "a.gcode"), printer: "Ender") == nil)
        #expect(PrintNotice(.resumed(file: "a.gcode"), printer: "Ender") == nil)
    }

    @Test("Every kind is on until switched off")
    func settings() throws {
        let defaults = try #require(UserDefaults(suiteName: "forge.tests.\(UUID().uuidString)"))
        #expect(PrintNotificationKind.allCases.allSatisfy { $0.isEnabled(in: defaults) })
        defaults.set(false, forKey: PrintNotificationKind.paused.settingKey)
        #expect(!PrintNotificationKind.paused.isEnabled(in: defaults))
        #expect(PrintNotificationKind.finished.isEnabled(in: defaults))
    }

    @Test("The doctor's story becomes the failure notice")
    func doctorFinding() async throws {
        let store = await PrinterStore.doctorPreview()
        let diagnosis = try #require(store.doctor.diagnosis)
        let finding = try #require(PrintMonitor.finding(for: .failed(file: DoctorPreviewData.file, message: nil), in: diagnosis))
        #expect(finding.contains(DoctorPreviewData.file))
        #expect(PrintMonitor.finding(for: .failed(file: "another.gcode", message: nil), in: diagnosis) == nil)
    }
}

/// A printer whose snapshots the test sends one by one.
actor ScriptedPrinter: PrinterConnection, JobControlling {
    let identity = PrinterIdentity(connector: ConnectorID("scripted"), printerModel: "Scripted")
    let capabilities: Set<PrinterCapability> = [.jobControlling]
    private(set) var connectionState: ConnectionState = .disconnected
    private var continuation: AsyncStream<PrinterSnapshot>.Continuation?
    private(set) var currentSnapshot = PrinterSnapshot()

    func connect() async throws { connectionState = .connected }
    func disconnect() async { connectionState = .disconnected }
    func snapshots() async -> AsyncStream<PrinterSnapshot> {
        let (stream, continuation) = AsyncStream<PrinterSnapshot>.makeStream()
        self.continuation = continuation
        return stream
    }
    func events() async -> AsyncStream<PrinterEvent> { AsyncStream { _ in } }
    func send(_ snapshot: PrinterSnapshot) {
        currentSnapshot = snapshot
        continuation?.yield(snapshot)
    }

    func files() async throws -> [RemoteFile] { [] }
    func startPrint(_ path: String) async throws {}
    func pausePrint() async throws {}
    func resumePrint() async throws {}
    func cancelPrint() async throws {}
}

@Suite("Print monitor", .serialized) @MainActor struct PrintMonitorTests {
    private func until(_ condition: @MainActor () -> Bool) async {
        for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test("A print's snapshots become notices and activity updates")
    func endToEnd() async {
        var notices: [PrintNotice] = []
        let host = RecordingActivityHost()
        let monitor = PrintMonitor(activities: PrintActivityController(host: host)) { notice, _ in notices.append(notice) }
        monitor.findingTimeout = .milliseconds(50)
        let store = PrinterStore()
        store.monitor = monitor
        let printer = ScriptedPrinter()
        store.attach(printer, address: "scripted.local")
        await until { store.link == .connected }

        for s in [snap(.idle), snap(.printing, layer: 1), snap(.printing, layer: 2), snap(.paused, message: "Filament runout"),
                  snap(.printing, layer: 3), snap(.error, message: "Heater fault")] {
            await printer.send(s)
            await until { store.snapshot == s }
        }
        await until { notices.count == 3 && !host.calls.isEmpty && !monitor.activities.isActive }
        #expect(notices.map(\.kind) == [.firstLayer, .paused, .failed])
        #expect(notices.last?.body.contains("Heater fault") == true)
        #expect(host.phases.first == .printing && host.phases.contains(.paused) && host.phases.last == .failed)
        await store.disconnect()
    }
}

@Suite("Intents") @MainActor struct IntentTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("What Siri says about the printer")
    func answers() {
        let printing = PrinterAnswers.status(snap(.printing), printer: "Ender", exportOnly: false, now: now)
        #expect(printing.contains("Ender is printing benchy") && printing.contains("50%") && printing.contains("left"))
        #expect(PrinterAnswers.status(snap(.paused, message: "Filament runout"), printer: "Ender", exportOnly: false).contains("Filament runout"))
        #expect(PrinterAnswers.status(PrinterSnapshot(firmware: .halted(message: "MCU shutdown\nmore")), printer: "Ender", exportOnly: false)
            == "Ender is halted: MCU shutdown")
        #expect(PrinterAnswers.status(PrinterSnapshot(), printer: "Ender", exportOnly: true).contains("export only"))
        #expect(PrinterAnswers.status(PrinterSnapshot(firmware: .ready), printer: "Ender", exportOnly: false) == "Ender is ready.")

        #expect(PrinterAnswers.timeLeft(snap(.printing), printer: "Ender", now: now).contains("1 hour"))
        #expect(PrinterAnswers.timeLeft(snap(.printing, timeLeft: nil), printer: "Ender", now: now).contains("about"))
        #expect(PrinterAnswers.timeLeft(snap(.complete), printer: "Ender") == "Ender isn't printing anything.")
        #expect(PrinterAnswers.timeLeft(snap(.paused), printer: "Ender").contains("paused"))
        #expect(PrinterAnswers.display("gcodes/benchy_0.2mm.gcode") == "benchy_0.2mm")
    }

    @Test("Pause and resume only in the right state, and only where the printer allows")
    func jobChecks() {
        #expect(JobIntentCheck.blocker(.pause, snapshot: snap(.printing), canControl: true, printer: "E") == nil)
        #expect(JobIntentCheck.blocker(.resume, snapshot: snap(.paused), canControl: true, printer: "E") == nil)
        #expect(JobIntentCheck.blocker(.pause, snapshot: snap(.paused), canControl: true, printer: "E") == "E is already paused.")
        #expect(JobIntentCheck.blocker(.resume, snapshot: snap(.printing), canControl: true, printer: "E") == "E is already printing.")
        #expect(JobIntentCheck.blocker(.pause, snapshot: snap(.complete), canControl: true, printer: "E") == "E isn't printing anything.")
        #expect(JobIntentCheck.blocker(.pause, snapshot: snap(.printing), canControl: false, printer: "E") != nil)
    }

    @Test("A connection is ready once its first snapshot arrives")
    func ready() async {
        let store = PrinterStore()
        store.attach(PreviewFullPrinter(), address: "preview")
        #expect(await PrinterAccess.ready(store, timeout: .seconds(5)))
        await store.disconnect()
    }

    @Test("Slice a File copies the model in and opens the Workspace")
    func sliceFile() throws {
        let url = try SliceFileIntent.copyIn(data: Data("solid x\nendsolid x\n".utf8), filename: "bracket.stl")
        #expect(url.lastPathComponent == "bracket.stl")
        #expect(FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
        let router = AppRouter()
        router.slice(url)
        #expect(router.sliceFile == url)
        #expect(SliceFileIntent.modelTypes.count >= 2)
    }

    @Test("Links and entities route to the right tab")
    func routing() {
        let router = AppRouter()
        #expect(router.open(URL(string: "forge://printer")!) && router.tab == .printer)
        #expect(router.open(URL(string: "forge://projects")!) && router.tab == .projects)
        #expect(!router.open(URL(string: "https://example.com")!))
        router.show(project: URL(filePath: "/tmp/Bracket"))
        #expect(router.tab == .projects && router.project == URL(filePath: "/tmp/Bracket"))
        router.showPrinter(nil, library: PrinterLibrary(records: []))
        #expect(router.tab == .printer)
    }

    @Test("Shortcuts are offered for every obvious intent")
    func shortcuts() {
        #expect(ForgeShortcuts.appShortcuts.count == 5)
    }
}
