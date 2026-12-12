// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// What Siri, Shortcuts and a person's own assistant hear about a printer (forge D-51), made
/// from a snapshot so it can be tested without App Intents.
enum PrinterAnswers {
    static func status(_ snapshot: PrinterSnapshot, printer: String, exportOnly: Bool, now: Date = .now) -> String {
        if exportOnly {
            return String(localized: "\(printer) is set up for export only, so Thingforge can't see what it's doing.")
        }
        switch snapshot.firmware {
        case .halted(let message):
            return message.map { String(localized: "\(printer) is halted: \(DoctorText.firstLine($0))") } ?? String(localized: "\(printer) is halted and needs a firmware restart.")
        case .starting: return String(localized: "\(printer) is starting up.")
        case .disconnected: return String(localized: "\(printer)'s host can't reach its firmware.")
        case .ready, .unknown: break
        }
        guard let job = snapshot.job else { return String(localized: "\(printer) is ready.") }
        let file = job.file.map(display) ?? String(localized: "a print")
        switch job.state {
        case .printing:
            var text = String(localized: "\(printer) is printing \(file), \(percent(snapshot.progress)) done")
            if let left = timeLeftPhrase(snapshot, now: now) { text += ", " + left }
            if let nozzle = snapshot.heater(role: .nozzle(0))?.actual, let bed = snapshot.heater(role: .bed)?.actual {
                text += ". " + String(localized: "Nozzle \(degrees(nozzle)), bed \(degrees(bed))")
            }
            return text + "."
        case .paused:
            return job.message.map { String(localized: "\(printer) is paused at \(percent(snapshot.progress)) of \(file): \($0)") }
                ?? String(localized: "\(printer) is paused at \(percent(snapshot.progress)) of \(file).")
        case .complete: return String(localized: "\(printer) finished \(file) and is ready.")
        case .cancelled: return String(localized: "\(printer) is ready. The last print, \(file), was cancelled.")
        case .error: return String(localized: "\(printer) stopped \(file) with an error. Open Thingforge to see why.")
        case .idle, .other: return String(localized: "\(printer) is ready.")
        }
    }

    static func timeLeft(_ snapshot: PrinterSnapshot, printer: String, now: Date = .now) -> String {
        guard let job = snapshot.job, snapshot.hasActiveJob else {
            return String(localized: "\(printer) isn't printing anything.")
        }
        let file = job.file.map(display) ?? String(localized: "The print")
        if job.state == .paused {
            return String(localized: "\(file) is paused at \(percent(snapshot.progress)).")
        }
        guard let left = timeLeftPhrase(snapshot, now: now) else {
            return String(localized: "\(file) is \(percent(snapshot.progress)) done; \(printer) hasn't estimated the time left yet.")
        }
        return String(localized: "\(file) has \(left).")
    }

    /// "1 hour, 20 minutes left, done about 14:32".
    static func timeLeftPhrase(_ snapshot: PrinterSnapshot, now: Date) -> String? {
        guard let left = PrinterStore.timeLeft(in: snapshot) else { return nil }
        let duration = Duration.seconds(max(60, left.seconds)).formatted(.units(allowed: [.hours, .minutes], width: .wide))
        let end = now.addingTimeInterval(left.seconds).formatted(date: .omitted, time: .shortened)
        return left.isEstimate
            ? String(localized: "about \(duration) left, done around \(end)")
            : String(localized: "\(duration) left, done at \(end)")
    }

    static func display(_ file: String) -> String {
        let name = (file as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension.lowercased()
        return ["gcode", "bgcode", "g", "gco"].contains(ext) ? (name as NSString).deletingPathExtension : name
    }

    static func percent(_ progress: Double?) -> String {
        (progress ?? 0).formatted(.percent.precision(.fractionLength(0)))
    }

    static func degrees(_ celsius: Double) -> String {
        Measurement(value: celsius.rounded(), unit: UnitTemperature.celsius).formatted(.measurement(width: .abbreviated, usage: .asProvided))
    }
}
