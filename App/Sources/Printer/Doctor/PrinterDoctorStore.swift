// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterDoctor
import PrinterKit

/// The printer doctor for the Printer tab (forge D-50): reads the printer's job history and
/// logs through the connection's read-only capabilities, runs the checks on the device, and
/// keeps the findings and the logs for the health card, the job summary, the preflight and
/// the log viewer. Never changes the printer.
@MainActor @Observable
final class PrinterDoctorStore {
    enum Phase: Equatable {
        /// The connection can't read logs or history.
        case unavailable
        case checking
        case ready
        case failed(String)
    }

    private(set) var phase: Phase = .unavailable
    private(set) var diagnosis: Diagnosis?
    /// The logs read, oldest first per source.
    private(set) var logs: [LogDocument] = []
    /// Each log's line levels, by file name, worked out once when the logs arrive.
    private(set) var levels: [String: [LogLevel]] = [:]
    /// The connection the logs came from, for reading further back and for a link to the
    /// whole file.
    private(set) var reader: (any LogReading)?

    /// AI "deep analysis" over the findings (D-50's second layer, through D-51's providers).
    /// Nothing sets it yet: whether it's free or paid is undecided.
    var interpreter: (any LogInterpreting)?

    /// When a check happens: the real clock, or a fixed one in previews and tests.
    var clock: @Sendable () -> Date = { Date() }

    private var task: Task<Void, Never>?
    private let collector: LogCollector
    private let doctor: PrinterDoctor

    init(collector: LogCollector = LogCollector(), doctor: PrinterDoctor = PrinterDoctor()) {
        self.collector = collector
        self.doctor = doctor
    }

    /// Reads and checks again. A refresh already running is replaced.
    func refresh(using connection: any PrinterConnection) {
        task?.cancel()
        phase = .checking
        let collector = collector, doctor = doctor, clock = clock
        task = Task {
            do {
                let result = try await Self.examine(connection, collector: collector, doctor: doctor, clock: clock)
                guard !Task.isCancelled else { return }
                logs = result.logs
                levels = result.levels
                reader = connection as? any LogReading
                diagnosis = result.diagnosis
                phase = .ready
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }

    /// Forget everything (another printer, or none).
    func reset() {
        task?.cancel()
        task = nil
        phase = .unavailable
        diagnosis = nil
        logs = []
        levels = [:]
        reader = nil
    }

    /// Show findings that already exist (previews, tests).
    func show(_ diagnosis: Diagnosis, logs: [LogDocument]) {
        task?.cancel()
        self.logs = logs
        levels = Self.levels(of: logs)
        self.diagnosis = diagnosis
        phase = .ready
    }

    /// The log a range points into.
    func document(for range: LogRange) -> LogDocument? {
        logs.first { $0.name == range.file && $0.source == range.source }
    }

    /// The preflight's concerns: none until the checks have run.
    var concerns: [PreflightConcern] { diagnosis?.concerns ?? [] }

    // MARK: Off the main actor

    private struct Result: Sendable {
        var logs: [LogDocument]
        var levels: [String: [LogLevel]]
        var diagnosis: Diagnosis
    }

    @concurrent
    private nonisolated static func examine(_ connection: any PrinterConnection, collector: LogCollector, doctor: PrinterDoctor,
                                            clock: @Sendable () -> Date) async throws -> Result {
        let collected = try await collector.collect(from: connection)
        let diagnosis = doctor.diagnose(history: collected.history, logs: collected.logs, at: clock())
        return Result(logs: collected.logs, levels: levels(of: collected.logs), diagnosis: diagnosis)
    }

    private nonisolated static func levels(of logs: [LogDocument]) -> [String: [LogLevel]] {
        Dictionary(logs.map { log in (log.name, log.lines.map { LogLevel.of($0, source: log.source) }) }, uniquingKeysWith: { a, _ in a })
    }
}
