// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import PrinterKit
import SwiftUI

/// What the Printer tab's hero says about the printer now: its state from the connection, the
/// firmware and the job, and the words around it. Plain values from the store, so every state
/// is tested without a view.
struct PrinterDashboardStatus: Equatable {
    /// A heater holding a target above this is warming up, or keeping warm, with no job.
    static let ambientCelsius = 40.0

    var state: PrinterStateBadge.State
    /// Replaces the state's word where the page knows more: "Halted", "Connecting…".
    var stateLabel: String?
    /// The job's file, or the printer's name when there's no job.
    var title: String
    /// "Layer 42 of 240".
    var layer: String?
    /// The fraction done, while a job runs or once it finished.
    var progress: Double?
    /// "1 hr, 12 min left".
    var timeLeft: String?
    /// When it should be done and where the estimate comes from: "Done about 14:32 · printer's estimate".
    var finish: String?
    /// What needs reading: why the connection failed, the firmware's message, the last error.
    var message: String?

    /// The state word: the page's own label, or the kit's word for the state.
    var stateWord: String { stateLabel ?? state.title }

    /// The live line under the printer's name and in the bar's subtitle: "Printing · 42%".
    var statusLine: String {
        guard let progress, state == .printing || state == .paused else { return stateWord }
        return "\(stateWord) · \(progress.formatted(.percent.precision(.fractionLength(0))))"
    }

    init(link: PrinterStore.Link, snapshot: PrinterSnapshot, timeLeft: (seconds: TimeInterval, isEstimate: Bool)?,
         lastError: String?, printerName: String, now: Date = .now, timeZone: TimeZone = .current) {
        let job = snapshot.job
        let reportsJob: Bool
        switch job?.state {
        case .printing, .paused, .complete, .cancelled, .error: reportsJob = link == .connected
        default: reportsJob = false
        }

        (state, stateLabel) = Self.state(link: link, snapshot: snapshot)
        title = reportsJob ? Self.fileName(job?.file) ?? printerName : printerName

        if reportsJob, let current = job?.layer, let total = job?.layerCount {
            layer = String(localized: "Layer \(current) of \(total)")
        }

        switch state {
        case .printing, .paused: progress = snapshot.progress ?? 0
        case .done: progress = 1
        default: progress = nil
        }

        if state == .printing || state == .paused, let timeLeft {
            let left = Duration.seconds(timeLeft.seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
            self.timeLeft = String(localized: "\(left) left")
            let done = now.addingTimeInterval(timeLeft.seconds).formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
            finish = timeLeft.isEstimate
                ? String(localized: "Done about \(done) · from file progress")
                : String(localized: "Done about \(done) · printer's estimate")
        }

        var lines: [String] = []
        if case .failed(let why) = link { lines.append(why) }
        if link == .connected, let firmware = snapshot.firmware.message { lines.append(firmware) }
        if let lastError { lines.append(lastError) }
        message = lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    @MainActor init(store: PrinterStore, printerName: String, now: Date = .now, timeZone: TimeZone = .current) {
        self.init(link: store.link, snapshot: store.snapshot, timeLeft: PrinterStore.timeLeft(in: store.snapshot),
                  lastError: store.lastError, printerName: printerName, now: now, timeZone: timeZone)
    }

    private static func state(link: PrinterStore.Link, snapshot: PrinterSnapshot) -> (PrinterStateBadge.State, String?) {
        switch link {
        case .idle: return (.offline, nil)
        case .connecting: return (.offline, String(localized: "Connecting…"))
        case .reconnecting(let attempt): return (.offline, String(localized: "Reconnecting (\(attempt))…"))
        case .failed: return (.offline, String(localized: "Can't Connect"))
        case .connected: break
        }
        switch snapshot.firmware {
        case .halted: return (.error, String(localized: "Halted"))
        case .starting: return (.error, String(localized: "Starting Up"))
        case .disconnected: return (.error, String(localized: "Firmware Offline"))
        case .ready, .unknown: break
        }
        switch snapshot.job?.state {
        case .printing: return (.printing, nil)
        case .paused: return (.paused, nil)
        case .complete: return (.done, nil)
        case .cancelled: return (.idle, String(localized: "Cancelled"))
        case .error: return (.error, String(localized: "Print Error"))
        default: break
        }
        let warming = snapshot.heaters.contains { ($0.target ?? 0) > ambientCelsius }
        return (warming ? .heating : .idle, nil)
    }

    /// The file as people read it: the last part of the host's path.
    private static func fileName(_ path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        return (path as NSString).lastPathComponent
    }
}

extension EnvironmentValues {
    /// The time the Printer tab's "Done about" counts from: nil reads the clock; snapshot tests
    /// fix it (with `\.timeZone`), so their pictures don't change with the hour.
    @Entry var printerClockNow: Date?
}
