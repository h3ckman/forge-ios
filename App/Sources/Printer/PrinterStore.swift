// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// The connected printer, for the Printer tab: live state from PrinterKit plus the
/// few actions v1 offers. Every command goes through Klipper via Moonraker.
@MainActor @Observable
final class PrinterStore {
    enum Link: Equatable { case idle, connecting, connected, reconnecting(Int), failed(String) }

    private(set) var link: Link = .idle
    private(set) var state = PrinterState()
    private(set) var lastError: String?
    private(set) var address = ""

    private var host: MoonrakerHost?
    private var tasks: [Task<Void, Never>] = []
    private var attempt: Task<Void, Never>?

    /// Connect to the printer at `address` (host name, IP, or URL). Safe to call again: the
    /// same address while connected or connecting does nothing. The attempt belongs to the
    /// store, not to the calling view, so a view appearing or going away doesn't cancel it.
    func connect(to address: String) {
        guard address != self.address || host == nil else { return }
        attempt?.cancel()
        self.address = address
        attempt = Task { await open(address) }
    }

    /// Try the same address again (after a failure, or the Pi coming back).
    func retry() { connect(to: address) }   // a failed attempt left no host, so this runs again

    func disconnect() async {
        attempt?.cancel()
        attempt = nil
        address = ""
        await teardown()
    }

    private func open(_ address: String) async {
        await teardown()
        guard !Task.isCancelled else { return }   // a newer attempt took over
        do {
            let endpoint = try MoonrakerEndpoint(address)
            let host = MoonrakerHost(configuration: .init(
                endpoint: endpoint,
                client: ClientInfo(name: "Forge", version: Self.appVersion, url: "https://github.com/h3ckman/forge-ios")))
            self.host = host
            link = .connecting
            tasks.append(Task { [weak self] in
                for await s in await host.states() { self?.state = s }
            })
            tasks.append(Task { [weak self] in
                for await event in await host.events() {
                    guard case .connection(let c) = event else { continue }
                    self?.link = Self.link(for: c)
                }
            })
            try await host.connect()
            guard !Task.isCancelled else { return }   // the newer attempt already tore this host down
            link = .connected
        } catch {
            guard !Task.isCancelled else { return }
            await teardown()   // leave no host behind, so retry() and the next connect run
            link = .failed(error.localizedDescription)
        }
    }

    /// Drop the current host. Clears state before awaiting, so a concurrent attempt never
    /// sees a host that is on its way out.
    private func teardown() async {
        let old = host
        host = nil
        tasks.forEach { $0.cancel() }
        tasks = []
        state = PrinterState()
        link = .idle
        await old?.disconnect()
    }

    // MARK: - Actions

    enum HeaterID: String { case extruder, bed = "heater_bed" }

    func setTarget(_ heater: HeaterID, celsius: Double) async {
        let target = max(0, celsius.rounded())
        await run { try await $0.runGCode("SET_HEATER_TEMPERATURE HEATER=\(heater.rawValue) TARGET=\(Int(target))") }
    }

    func pause() async { await run { try await $0.pausePrint() } }
    func resume() async { await run { try await $0.resumePrint() } }
    func cancel() async { await run { try await $0.cancelPrint() } }
    func emergencyStop() async { await run { try await $0.emergencyStop() } }
    /// After an emergency stop or a shutdown, Klipper needs this before it accepts commands.
    func firmwareRestart() async { await run { try await $0.runGCode("FIRMWARE_RESTART") } }

    private func run(_ action: (MoonrakerHost) async throws -> Void) async {
        guard let host else { lastError = "Not connected"; return }
        do { try await action(host); lastError = nil } catch { lastError = error.localizedDescription }
    }

    // MARK: - Derived

    /// Progress 0…1 from the file position (virtual_sdcard), falling back to M73.
    var progress: Double? { state.virtualSDCard.progress ?? state.display.progress }

    /// Time left, estimated from print time so far and file progress. Moonraker sends no
    /// ETA; this one says what it is in the UI ("from file progress").
    var timeLeft: TimeInterval? {
        guard let p = progress, p > 0.01, p < 1, let spent = state.print.printDuration, spent > 0 else { return nil }
        return spent * (1 - p) / p
    }

    var isPrinting: Bool { state.print.state == .printing }
    var isPaused: Bool { state.print.state == .paused }
    var hasJob: Bool { isPrinting || isPaused }

    private static func link(for c: ConnectionState) -> Link {
        switch c {
        case .disconnected: .idle
        case .connecting: .connecting
        case .connected: .connected
        case .reconnecting(let attempt, _): .reconnecting(attempt)
        case .failed(let e): .failed(e.localizedDescription)
        }
    }

    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }
}
