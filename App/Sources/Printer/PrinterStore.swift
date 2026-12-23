// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import Foundation
import Observation
import PrinterKit

/// The printer for the Printer tab: live state from whichever connector the person set
/// up, plus the actions its capabilities allow (forge D-39). Nothing here asks which
/// connector it is.
@MainActor @Observable
final class PrinterStore {
    enum Link: Equatable { case idle, connecting, connected, reconnecting(Int), failed(String) }

    private(set) var link: Link = .idle {
        didSet { if link != .connected, oldValue == .connected { monitor?.lostConnection() } }
    }
    private(set) var snapshot = PrinterSnapshot()
    private(set) var capabilities: Set<PrinterCapability> = []
    private(set) var identity: PrinterIdentity?
    private(set) var lastError: String?
    /// What the status line shows for where the printer is.
    private(set) var address = ""

    private(set) var connection: (any PrinterConnection)?
    /// The latest webcam list, when the connection has cameras.
    private(set) var webcams: [Webcam] = []
    /// The last minute of the heaters' temperatures, for the chart.
    private(set) var readings = HeaterReadings()
    /// What the readings are stamped with: the real clock, or a fixed one in tests.
    var clock: @Sendable () -> Date = { Date() }
    /// The printer doctor's checks over this printer's logs and jobs (forge D-50).
    let doctor = PrinterDoctorStore()
    /// Notifications and the Live Activity follow this store when set (the app's own
    /// printer; not the short-lived connections of a sheet or an intent).
    var monitor: PrintMonitor?
    /// The job state in the last snapshot, to check again when a job ends.
    private var lastJobState: JobState?
    private var target: Target?
    private var record: PrinterRecord?
    private var tasks: [Task<Void, Never>] = []
    private var attempt: Task<Void, Never>?

    /// What a connection is made from: the saved printer's id and connection, or nothing
    /// for export only. A changed address, connector or API key is a new target.
    struct Target: Hashable {
        var id: UUID?
        var connection: PrinterRecord.Connection?

        init(_ record: PrinterRecord?) {
            id = record?.id
            connection = record?.connection
        }
    }

    /// Connect to a saved printer, or to export only when there's none. Safe to call again:
    /// the same target while connected or connecting does nothing; a changed one (another
    /// printer, a new address or API key) reconnects. The attempt belongs to the store, not
    /// to the calling view, so a view appearing or going away doesn't cancel it.
    func connect(to record: PrinterRecord?) {
        let target = Target(record)
        guard target != self.target || connection == nil else { return }
        attempt?.cancel()
        self.target = target
        self.record = record
        address = record?.connection.address ?? ""
        attempt = Task {
            let interval = Signposts.begin("printer.connect", .printer)
            defer { interval.end() }
            do {
                await open(try PrinterConnectors.makeConnection(for: record, appVersion: Self.appVersion))
            } catch {
                link = .failed(PrinterErrorText.connecting(error))
            }
        }
    }

    /// The target the store is connected or connecting to (tests).
    var currentTarget: Target? { target }

    /// The saved printer's name, for notifications, the Live Activity and Siri.
    var printerName: String { record?.name ?? identity?.printerModel ?? String(localized: "Printer") }
    var printerID: UUID? { record?.id }

    /// Show a connection that already exists (previews and tests). With `record`, it counts as
    /// that printer's connection, so `connect(to:)` the same printer keeps it.
    func attach(_ connection: any PrinterConnection, address: String, as record: PrinterRecord? = nil) {
        attempt?.cancel()
        if let record {
            target = Target(record)
            self.record = record
        }
        self.address = address
        attempt = Task { await open(connection) }
    }

    /// Try the same printer again (after a failure, or the printer coming back).
    func retry() {
        guard target != nil else { return }
        target = nil   // so connect(to:) runs again
        connect(to: record)
    }

    func disconnect() async {
        attempt?.cancel()
        attempt = nil
        target = nil
        record = nil
        address = ""
        await teardown()
    }

    private func open(_ connection: any PrinterConnection) async {
        await teardown()
        guard !Task.isCancelled else { return }   // a newer attempt took over
        self.connection = connection
        link = .connecting
        tasks.append(Task { [weak self] in
            for await s in await connection.snapshots() { self?.receive(s) }
        })
        tasks.append(Task { [weak self] in
            for await event in await connection.events() {
                switch event {
                case .connection(let c): self?.link = Self.link(for: c)
                case .capabilities(let c): self?.capabilities = c
                case .identity(let i): self?.identity = i
                default: continue
                }
            }
        })
        do {
            try await connection.connect()
            guard !Task.isCancelled else { return }   // the newer attempt already tore this down
            capabilities = await connection.capabilities
            identity = await connection.identity
            link = .connected
            checkHealth()
            await loadWebcams()
        } catch {
            guard !Task.isCancelled else { return }
            await teardown()   // leave no connection behind, so retry() and the next connect run
            link = .failed(PrinterErrorText.connecting(error))
        }
    }

    /// Drop the current connection. Clears state before awaiting, so a concurrent attempt
    /// never sees a connection that is on its way out.
    private func teardown() async {
        let old = connection
        connection = nil
        tasks.forEach { $0.cancel() }
        tasks = []
        snapshot = PrinterSnapshot()
        capabilities = []
        identity = nil
        webcams = []
        readings = HeaterReadings()
        lastJobState = nil
        doctor.reset()
        monitor?.reset()
        link = .idle
        await old?.disconnect()
    }

    private func receive(_ new: PrinterSnapshot) {
        let before = lastJobState
        snapshot = new
        readings.record(new.heaters, at: clock())
        lastJobState = new.job?.state
        monitor?.receive(new, from: self)
        // A job just ended: read the logs again for what ended it.
        if before == .printing || before == .paused, let state = new.job?.state, state != .printing, state != .paused {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))   // Moonraker writes the history entry after the state change
                self?.checkHealth()
            }
        }
    }

    /// Runs the printer doctor's checks, when the connection can read logs or history.
    func checkHealth() {
        guard let connection, link == .connected, can(.logReading) || can(.jobHistory) else {
            if !(can(.logReading) || can(.jobHistory)) { doctor.reset() }
            return
        }
        doctor.refresh(using: connection)
    }

    // MARK: - Capabilities

    func can(_ capability: PrinterCapability) -> Bool { capabilities.contains(capability) }

    /// The connection as a capability protocol, only when that capability is available now.
    private func capability<P>(_ capability: PrinterCapability, as _: P.Type) -> P? {
        guard can(capability) else { return nil }
        return connection as? P
    }

    /// True when the only thing this printer can do is take files (tier 0).
    var isExportOnly: Bool { link == .connected && capabilities == [.fileUploading] && snapshot.firmware == .unknown }

    // MARK: - Actions

    func setTarget(_ heater: Heater.ID, celsius: Double) async {
        guard let temperatures = capability(.temperatureControlling, as: (any TemperatureControlling).self) else { return }
        let target = max(0, celsius.rounded())
        await run { try await temperatures.setTargetTemperature(target, for: heater) }
    }

    func pause() async { await job { try await $0.pausePrint() } }
    func resume() async { await job { try await $0.resumePrint() } }
    func cancel() async { await job { try await $0.cancelPrint() } }

    func emergencyStop() async {
        guard let stopper = capability(.emergencyStopping, as: (any EmergencyStopping).self) else { return }
        await run { try await stopper.emergencyStop() }
    }

    /// The recovery the printer offers after a halt (Klipper's firmware restart), if any.
    var recoveryAction: RecoveryAction? {
        guard can(.macroRunning), case .halted = snapshot.firmware else { return nil }
        return .firmwareRestart
    }

    func recover(_ action: RecoveryAction) async {
        guard let macros = capability(.macroRunning, as: (any MacroRunning).self) else { return }
        await run { try await macros.perform(action) }
    }

    /// Sends a file to the printer without starting it. Starting goes through the
    /// preflight (D-17): `preflight(for:)`, then `uploadAndPrint`.
    func send(_ data: Data, filename: String) async -> UploadResult? {
        guard let uploader = capability(.fileUploading, as: (any FileUploading).self) else { return nil }
        do {
            let result = try await uploader.upload(data, filename: filename, options: UploadOptions())
            lastError = nil
            return result
        } catch {
            lastError = PrinterErrorText.uploading(error)
            return nil
        }
    }

    /// True when the printer can take a file and start it: what Upload and print needs.
    var canUploadAndPrint: Bool {
        can(.fileUploading) && can(.jobControlling) && connection is any FileUploading & JobControlling
    }

    /// The preflight for a print on this printer now (forge D-17).
    func preflight(machine: MachineDefinition?, hardware: HardwareSnapshot?, requirements: PrintRequirements) -> Preflight {
        Preflight(connected: link == .connected, snapshot: snapshot, capabilities: capabilities, machine: machine, hardware: hardware,
                  requirements: requirements, concerns: doctor.concerns)
    }

    /// Uploads and starts a print, only with the clearance a confirmed preflight hands out.
    /// Returns the result, or nil with `lastError` set to what happened, whether the file is
    /// on the printer, and what to do.
    func uploadAndPrint(_ data: Data, filename: String, clearance: Clearance) async -> UploadResult? {
        guard canUploadAndPrint, let printer = connection as? any FileUploading & JobControlling else { return nil }
        do {
            let result = try await PrintStart.uploadAndPrint(data, filename: filename, on: printer, clearance: clearance)
            lastError = nil
            return result
        } catch {
            lastError = PrinterErrorText.starting(error)
            return nil
        }
    }

    /// The camera to show with the bed check: the first enabled one with a still image.
    var preflightWebcam: Webcam? { webcams.first { $0.isEnabled && $0.snapshotURL != nil } }

    private func loadWebcams() async {
        guard let cameras = capability(.webcams, as: (any Webcams).self) else { return }
        webcams = (try? await cameras.webcams()) ?? []
    }

    private func job(_ action: (any JobControlling) async throws -> Void) async {
        guard let jobs = capability(.jobControlling, as: (any JobControlling).self) else { return }
        await run { try await action(jobs) }
    }

    private func run(_ action: () async throws -> Void) async {
        do { try await action(); lastError = nil } catch {
            lastError = (error as? PrinterError).map(PrinterErrorText.explained) ?? error.localizedDescription
        }
    }

    // MARK: - Derived

    var progress: Double? { snapshot.progress }

    /// Time left: the printer's own estimate where it has one, else estimated from the
    /// printing time so far and progress (`timeLeft(in:)` says which).
    var timeLeft: TimeInterval? { Self.timeLeft(in: snapshot)?.seconds }

    /// Time left in a snapshot, and whether it was estimated from file progress rather than
    /// given by the printer. Shared with the Live Activity and the intents.
    nonisolated static func timeLeft(in snapshot: PrinterSnapshot) -> (seconds: TimeInterval, isEstimate: Bool)? {
        if let left = snapshot.job?.timeLeft { return (left, false) }
        guard let p = snapshot.progress, p > 0.01, p < 1, let spent = snapshot.job?.printingTime, spent > 0 else { return nil }
        return (spent * (1 - p) / p, true)
    }

    var isPaused: Bool { snapshot.job?.state == .paused }
    var hasJob: Bool { snapshot.hasActiveJob }

    private static func link(for c: ConnectionState) -> Link {
        switch c {
        case .disconnected: .idle
        case .connecting: .connecting
        case .connected: .connected
        case .reconnecting(let attempt, _): .reconnecting(attempt)
        case .failed(let e): .failed(PrinterErrorText.connecting(e))
        }
    }

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }
}
