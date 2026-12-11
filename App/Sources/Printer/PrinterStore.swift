// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// The printer for the Printer tab: live state from whichever connector the person set
/// up, plus the actions its capabilities allow (forge D-39). Nothing here asks which
/// connector it is.
@MainActor @Observable
final class PrinterStore {
    enum Link: Equatable { case idle, connecting, connected, reconnecting(Int), failed(String) }

    private(set) var link: Link = .idle
    private(set) var snapshot = PrinterSnapshot()
    private(set) var capabilities: Set<PrinterCapability> = []
    private(set) var identity: PrinterIdentity?
    private(set) var lastError: String?
    /// What the status line shows for where the printer is.
    private(set) var address = ""

    private(set) var connection: (any PrinterConnection)?
    private var setup: PrinterSetup?
    private var tasks: [Task<Void, Never>] = []
    private var attempt: Task<Void, Never>?

    /// Connect to the printer that was set up. Safe to call again: the same setup while
    /// connected or connecting does nothing. The attempt belongs to the store, not to the
    /// calling view, so a view appearing or going away doesn't cancel it.
    func connect(to setup: PrinterSetup) {
        guard setup != self.setup || connection == nil else { return }
        attempt?.cancel()
        self.setup = setup
        address = setup.address
        attempt = Task {
            do {
                await open(try setup.makeConnection(appVersion: Self.appVersion))
            } catch {
                link = .failed(error.localizedDescription)
            }
        }
    }

    /// Show a connection that already exists (previews).
    func attach(_ connection: any PrinterConnection, address: String) {
        attempt?.cancel()
        self.address = address
        attempt = Task { await open(connection) }
    }

    /// Try the same printer again (after a failure, or the printer coming back).
    func retry() {
        guard let setup else { return }
        self.setup = nil   // so connect(to:) runs again
        connect(to: setup)
    }

    func disconnect() async {
        attempt?.cancel()
        attempt = nil
        setup = nil
        address = ""
        await teardown()
    }

    private func open(_ connection: any PrinterConnection) async {
        await teardown()
        guard !Task.isCancelled else { return }   // a newer attempt took over
        self.connection = connection
        link = .connecting
        tasks.append(Task { [weak self] in
            for await s in await connection.snapshots() { self?.snapshot = s }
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
        } catch {
            guard !Task.isCancelled else { return }
            await teardown()   // leave no connection behind, so retry() and the next connect run
            link = .failed(error.localizedDescription)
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
        link = .idle
        await old?.disconnect()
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
    /// preflight (D-17), which comes with the files list.
    func send(_ data: Data, filename: String) async -> UploadResult? {
        guard let uploader = capability(.fileUploading, as: (any FileUploading).self) else { return nil }
        do {
            let result = try await uploader.upload(data, filename: filename, options: UploadOptions())
            lastError = nil
            return result
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    private func job(_ action: (any JobControlling) async throws -> Void) async {
        guard let jobs = capability(.jobControlling, as: (any JobControlling).self) else { return }
        await run { try await action(jobs) }
    }

    private func run(_ action: () async throws -> Void) async {
        do { try await action(); lastError = nil } catch { lastError = error.localizedDescription }
    }

    // MARK: - Derived

    var progress: Double? { snapshot.progress }

    /// Time left: the printer's own estimate where it has one, else estimated from the
    /// printing time so far and progress (`isTimeLeftEstimated` says which, for the UI).
    var timeLeft: TimeInterval? {
        if let left = snapshot.job?.timeLeft { return left }
        guard let p = progress, p > 0.01, p < 1, let spent = snapshot.job?.printingTime, spent > 0 else { return nil }
        return spent * (1 - p) / p
    }

    var isTimeLeftEstimated: Bool { snapshot.job?.timeLeft == nil }

    var isPrinting: Bool { snapshot.job?.state == .printing }
    var isPaused: Bool { snapshot.job?.state == .paused }
    var hasJob: Bool { snapshot.hasActiveJob }

    private static func link(for c: ConnectionState) -> Link {
        switch c {
        case .disconnected: .idle
        case .connecting: .connecting
        case .connected: .connected
        case .reconnecting(let attempt, _): .reconnecting(attempt)
        case .failed(let e): .failed(e.localizedDescription)
        }
    }

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }
}
