// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// What the whole app shares: the selected printer's connection (the Printer tab, the
/// system surfaces and the intents all see the same one) and its monitor.
@MainActor
final class AppServices {
    static let shared = AppServices()

    let printer: PrinterStore
    let monitor: PrintMonitor

    init(printer: PrinterStore = PrinterStore(), monitor: PrintMonitor = PrintMonitor()) {
        self.printer = printer
        self.monitor = monitor
        printer.monitor = monitor
    }
}

/// Errors an intent reports in words.
enum PrinterAccessError: LocalizedError {
    case noPrinter
    case unreachable(String)
    case cannot(String)

    var errorDescription: String? {
        switch self {
        case .noPrinter: String(localized: "No printer is set up in Thingforge. Add one in Settings › Printers.")
        case .unreachable(let name): String(localized: "Thingforge can't reach \(name) right now.")
        case .cannot(let what): what
        }
    }
}

/// A live connection for an intent: the app's own when it's the selected printer (connecting
/// it if the app was launched in the background), a short-lived one for another printer.
@MainActor
enum PrinterAccess {
    static func with<T>(_ id: UUID?, library: PrinterLibrary = .shared, services: AppServices = .shared,
                        timeout: Duration = .seconds(10), _ body: (PrinterStore) async throws -> T) async throws -> T {
        guard let record = id.flatMap({ id in library.records.first { $0.id == id } }) ?? library.selected else {
            throw PrinterAccessError.noPrinter
        }
        let shared = record.id == library.selected?.id
        let store = shared ? services.printer : PrinterStore()
        store.connect(to: record)
        defer { if !shared { Task { await store.disconnect() } } }
        guard await ready(store, timeout: timeout) else { throw PrinterAccessError.unreachable(record.name) }
        return try await body(store)
    }

    /// Connected and with a first snapshot (or connected a moment, for printers that never
    /// send one, such as export only).
    static func ready(_ store: PrinterStore, timeout: Duration) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        var connectedSince: ContinuousClock.Instant?
        while clock.now < deadline {
            switch store.link {
            case .connected:
                if store.snapshot != PrinterSnapshot() { return true }
                if let since = connectedSince, clock.now - since > .seconds(2) { return true }
                connectedSince = connectedSince ?? clock.now
            case .failed:
                return false
            default:
                connectedSince = nil
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return false
    }
}
