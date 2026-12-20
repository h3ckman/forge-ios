// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// The simulated printer of demo mode: a Klipper-like printer that is part way through
/// printing the sample vase, with every control the Printer tab shows. Nothing leaves the
/// device and nothing moves: commands change the simulation only.
///
/// The print advances with the clock, so the tab looks alive; a sent file starts a new
/// print, and pause, resume, cancel and the emergency stop behave as on a real printer. With
/// the rebuilt screens it also keeps a history of earlier prints, finished and stopped.
actor DemoPrinter: PrinterConnection, FileUploading, JobControlling, EmergencyStopping, TemperatureControlling, MacroRunning,
    JobHistory {
    /// The sample print: the file in the sample project, how long it takes, how far it is.
    static let sampleFile = "Twisted Vase.gcode"
    static let sampleDuration: TimeInterval = 3 * 3600 + 12 * 60
    static let sampleLayers = 450
    static let sampleStart = 0.62
    /// Millimetres of filament the whole sample print takes.
    static let sampleFilament = 4_000.0

    let identity = PrinterIdentity(
        connector: .demo, printerModel: String(localized: "Simulated printer"), firmware: "Klipper (simulated)",
        host: String(localized: "Thingforge demo"), buildVolume: BuildVolume(x: 220, y: 220, z: 250)
    )
    let capabilities: Set<PrinterCapability>
    private(set) var connectionState: ConnectionState = .disconnected

    private var firmware: FirmwareState = .ready
    private var job: PrintJob?
    /// When the running job would have started had it never paused, so progress follows
    /// the clock; `nil` while paused or idle.
    private var startedAt: Date?
    private var duration = DemoPrinter.sampleDuration
    private var progress: Double = 0
    private var targets: [Heater.ID: Double] = ["extruder": 210, "heater_bed": 60]
    private var files: [RemoteFile]
    private var ticker: Task<Void, Never>?
    private var snapshotStreams: [UUID: AsyncStream<PrinterSnapshot>.Continuation] = [:]
    private var eventStreams: [UUID: AsyncStream<PrinterEvent>.Continuation] = [:]
    private let clock: @Sendable () -> Date

    /// - Parameter keepsHistory: lists `.jobHistory`, which only the rebuilt screens show.
    init(clock: @escaping @Sendable () -> Date = Date.init, keepsHistory: Bool = OverhaulSwitch.rebuilt.isOn) {
        self.clock = clock
        var capabilities: Set<PrinterCapability> = [.fileUploading, .jobControlling, .emergencyStopping, .temperatureControlling, .macroRunning]
        if keepsHistory { capabilities.insert(.jobHistory) }
        self.capabilities = capabilities
        let now = clock()
        files = [
            RemoteFile(path: Self.sampleFile, modified: now.addingTimeInterval(-2 * 3600), size: 1_400_000),
            RemoteFile(path: "Desk Gear.gcode", modified: now.addingTimeInterval(-26 * 3600), size: 820_000),
            RemoteFile(path: "Calibration Cube.gcode", modified: now.addingTimeInterval(-74 * 3600), size: 310_000),
        ]
        progress = Self.sampleStart
        startedAt = now.addingTimeInterval(-Self.sampleStart * Self.sampleDuration)
        job = PrintJob(state: .printing, file: Self.sampleFile)
    }

    var currentSnapshot: PrinterSnapshot { snapshot(at: clock()) }

    func connect() async throws {
        connectionState = .connected
        emit(.connection(.connected))
        emit(.firmware(firmware))
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                await self?.tick()
            }
        }
    }

    func disconnect() async {
        ticker?.cancel()
        ticker = nil
        connectionState = .disconnected
        emit(.connection(.disconnected))
        snapshotStreams.values.forEach { $0.finish() }
        eventStreams.values.forEach { $0.finish() }
        snapshotStreams = [:]
        eventStreams = [:]
    }

    func snapshots() async -> AsyncStream<PrinterSnapshot> {
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterSnapshot.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        snapshotStreams[id] = continuation
        continuation.onTermination = { [weak self] _ in Task { await self?.dropSnapshots(id) } }
        continuation.yield(currentSnapshot)
        return stream
    }

    func events() async -> AsyncStream<PrinterEvent> {
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterEvent.self, bufferingPolicy: .bufferingNewest(32))
        let id = UUID()
        eventStreams[id] = continuation
        continuation.onTermination = { [weak self] _ in Task { await self?.dropEvents(id) } }
        return stream
    }

    // MARK: Files and jobs

    func files() async throws -> [RemoteFile] { files }

    func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        let file = RemoteFile(path: filename, modified: clock(), size: data.count)
        files.removeAll { $0.path == filename }
        files.insert(file, at: 0)
        emit(.filesChanged(action: "create_file", file: file))
        if options.startPrint { try await startPrint(filename) }
        return UploadResult(file: file, printStarted: options.startPrint)
    }

    func deleteFile(_ path: String) async throws {
        files.removeAll { $0.path == path }
        emit(.filesChanged(action: "delete_file", file: RemoteFile(path: path)))
    }

    func startPrint(_ path: String) async throws {
        try requireReady()
        guard job.map({ !Self.isActive($0.state) }) ?? true else {
            throw PrinterError.notAllowed(String(localized: "The printer is already printing."))
        }
        targets = ["extruder": 210, "heater_bed": 60]
        duration = path == Self.sampleFile ? Self.sampleDuration : 45 * 60
        progress = 0
        startedAt = clock()
        job = PrintJob(state: .printing, file: path)
        publish()
    }

    func pausePrint() async throws {
        guard job?.state == .printing else { return }
        progress = currentProgress(at: clock())
        startedAt = nil
        job?.state = .paused
        publish()
    }

    func resumePrint() async throws {
        guard job?.state == .paused else { return }
        startedAt = clock().addingTimeInterval(-progress * duration)
        job?.state = .printing
        publish()
    }

    func cancelPrint() async throws {
        guard let state = job?.state, Self.isActive(state) else { return }
        progress = currentProgress(at: clock())
        startedAt = nil
        job?.state = .cancelled
        targets = [:]
        publish()
    }

    func emergencyStop() async throws {
        progress = currentProgress(at: clock())
        startedAt = nil
        if let state = job?.state, Self.isActive(state) { job?.state = .error }
        targets = [:]
        firmware = .halted(message: String(localized: "Emergency stop (simulated)"))
        emit(.firmware(firmware))
        publish()
    }

    func setTargetTemperature(_ celsius: Double, for heater: Heater.ID) async throws {
        try requireReady()
        targets[heater] = max(0, celsius)
        publish()
    }

    func macros() async throws -> [Macro] {
        [Macro(name: "PRINT_START"), Macro(name: "PRINT_END"), Macro(name: "LOAD_FILAMENT"), Macro(name: "UNLOAD_FILAMENT")]
    }

    func runMacro(_ name: String, parameters: [String: String]) async throws {
        try requireReady()
        emit(.console("// \(name) (simulated)"))
    }

    /// The sample prints before the running one, newest first: the gear and the cube finished,
    /// and a cube stopped part way when its first layer came loose.
    func history(limit: Int) async throws -> [JobRecord] {
        let now = clock()
        func job(_ id: String, _ file: String, _ state: JobState, endedHoursAgo: Double, minutes: Double, filament: Double,
                 status: String) -> JobRecord {
            let ended = now.addingTimeInterval(-endedHoursAgo * 3600)
            return JobRecord(id: id, file: file, state: state, started: ended.addingTimeInterval(-minutes * 60), ended: ended,
                             printingTime: minutes * 60, filamentUsed: filament, hostStatus: status)
        }
        let records = [
            job("000004", "Desk Gear.gcode", .complete, endedHoursAgo: 25, minutes: 58, filament: 2_150, status: "completed"),
            job("000003", "Calibration Cube.gcode", .cancelled, endedHoursAgo: 73, minutes: 6, filament: 190, status: "cancelled"),
            job("000002", "Calibration Cube.gcode", .complete, endedHoursAgo: 74, minutes: 31, filament: 1_020, status: "completed"),
        ]
        return Array(records.prefix(max(0, limit)))
    }

    var recoveryActions: [RecoveryAction] { firmware.isReady ? [] : [.firmwareRestart] }

    func perform(_ action: RecoveryAction) async throws {
        firmware = .ready
        emit(.firmware(firmware))
        publish()
    }

    // MARK: The simulation

    private func tick() {
        let now = clock()
        if job?.state == .printing, currentProgress(at: now) >= 1 {
            progress = 1
            startedAt = nil
            job?.state = .complete
            targets = [:]
        }
        publish(at: now)
    }

    private func currentProgress(at now: Date) -> Double {
        guard let startedAt, job?.state == .printing else { return progress }
        return min(1, max(0, now.timeIntervalSince(startedAt) / duration))
    }

    private func snapshot(at now: Date) -> PrinterSnapshot {
        let p = currentProgress(at: now)
        var current = job
        if var running = current {
            let elapsed = p * duration
            running.elapsed = elapsed
            running.printingTime = elapsed
            running.timeLeft = Self.isActive(running.state) ? (1 - p) * duration : nil
            running.filamentUsed = p * Self.sampleFilament
            running.layerCount = Self.sampleLayers
            running.layer = max(1, Int((p * Double(Self.sampleLayers)).rounded(.up)))
            current = running
        }
        let printing = current?.state == .printing
        // A small, steady wobble around each target, as a real heater holds it.
        let t = now.timeIntervalSinceReferenceDate
        func actual(_ id: Heater.ID, room: Double, phase: Double) -> Double {
            guard let target = targets[id], target > 0 else { return room }
            return ((target + 0.4 * sin(t / 3 + phase)) * 10).rounded() / 10
        }
        return PrinterSnapshot(
            firmware: firmware,
            heaters: [
                Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: actual("extruder", room: 24.8, phase: 0),
                       target: targets["extruder"] ?? 0, power: printing ? 0.42 : 0),
                Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: actual("heater_bed", room: 23.9, phase: 1.7),
                       target: targets["heater_bed"] ?? 0, power: printing ? 0.31 : 0),
            ],
            job: current,
            progress: current == nil ? nil : p,
            position: Position(x: 110 + 28 * cos(t), y: 110 + 28 * sin(t), z: 0.2 + p * 90),
            homedAxes: firmware.isReady ? [.x, .y, .z] : [],
            speedFactor: 1,
            flowFactor: 1,
            fans: [Fan(id: "fan", role: .partCooling, name: "fan", speed: printing ? 1 : 0)]
        )
    }

    private func requireReady() throws {
        guard firmware.isReady else {
            throw PrinterError.notAllowed(String(localized: "The simulated printer is stopped. Restart its firmware first."))
        }
    }

    private static func isActive(_ state: JobState) -> Bool { state == .printing || state == .paused }

    private func publish(at now: Date? = nil) {
        let snapshot = snapshot(at: now ?? clock())
        snapshotStreams.values.forEach { $0.yield(snapshot) }
    }

    private func emit(_ event: PrinterEvent) {
        eventStreams.values.forEach { $0.yield(event) }
    }

    private func dropSnapshots(_ id: UUID) { snapshotStreams[id] = nil }
    private func dropEvents(_ id: UUID) { eventStreams[id] = nil }
}
