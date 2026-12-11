// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterDoctor
import PrinterKit

/// The printer doctor's findings in words. The checks return facts; every sentence the
/// person reads is made here, from the app's strings.
enum DoctorText {
    // MARK: Health

    static func health(_ severity: Severity) -> String {
        switch severity {
        case .ok: String(localized: "Healthy")
        case .watch: String(localized: "Worth a look")
        case .problem: String(localized: "Needs attention")
        }
    }

    /// One line under the health title: the worst finding, or that nothing is wrong.
    static func summary(_ diagnosis: Diagnosis) -> String {
        guard let worst = diagnosis.concernsFound.first else {
            return String(localized: "Nothing wrong in the printer's logs and recent jobs.")
        }
        let others = diagnosis.concernsFound.count - 1
        return others > 0 ? String(localized: "\(title(worst)), and \(others) more.") : title(worst)
    }

    // MARK: Findings

    static func title(_ finding: Finding) -> String {
        switch finding.kind {
        case .jobEnd(let end): jobTitle(end)
        case .heaterGlitches(let g): String(localized: "\(heater(g.role)) reading glitches")
        case .heaterOscillation(let o): String(localized: "\(heater(o.role)) temperature swings")
        case .mcuTiming(let m): m.mcu == "mcu" ? String(localized: "Controller board link") : String(localized: "Link to board \(m.mcu)")
        }
    }

    static func detail(_ finding: Finding) -> String {
        switch finding.kind {
        case .jobEnd(let end):
            return story(end)
        case .heaterGlitches(let g):
            var text = String(localized: "The \(heater(g.role, capitalized: false)) reading jumped \(g.count) times while its target held: \(g.drops) drops, \(g.spikes) spikes.")
            if g.dropsAtFullPower > 0 {
                text += " " + String(localized: "\(g.dropsAtFullPower) drops came with the heater at full power, so the heater wasn't losing heat; the reading was wrong.")
            }
            if let landing = g.typicalLanding, g.drops >= 3 {
                text += " " + String(localized: "Most drops land near \(celsius(landing)).")
            }
            if let worst = g.worst.first {
                text += " " + String(localized: "Worst: \(celsius(worst.from)) → \(celsius(worst.to)) in \(seconds(worst.interval)).")
            }
            return text
        case .heaterOscillation(let o):
            return String(localized: "The \(heater(o.role, capitalized: false)) swung up to \(celsius(o.amplitude)) either side of \(celsius(o.target)), \(o.cycles) times in \(Int(o.minutes.rounded())) minutes.")
        case .mcuTiming(let m):
            var parts: [String] = []
            if m.timerTooClose > 0 { parts.append(String(localized: "“Timer too close” \(m.timerTooClose)×")) }
            if m.lostCommunication > 0 { parts.append(String(localized: "lost communication \(m.lostCommunication)×")) }
            if m.timeouts > 0 { parts.append(String(localized: "timeouts \(m.timeouts)×")) }
            if m.retransmitEvents > 0 { parts.append(String(localized: "data resent in \(m.retransmitEvents) seconds")) }
            if m.invalidBytes > 0 { parts.append(String(localized: "\(m.invalidBytes) corrupt bytes")) }
            return String(localized: "In the log: \(parts.formatted(.list(type: .and))).")
        }
    }

    /// What to do about it, where there's something to do.
    static func nextStep(_ finding: Finding) -> String? {
        switch finding.kind {
        case .jobEnd(let end): nextStep(end)
        case .heaterGlitches(let g): sensorAdvice(g.role)
        case .heaterOscillation(let o): String(localized: "Re-run PID tuning for the \(heater(o.role, capitalized: false)) at \(celsius(o.target)).")
        case .mcuTiming(let m):
            m.timerTooClose > 0
                ? String(localized: "The host fell behind: keep other work off it while printing, and check its power supply and temperature.")
                : String(localized: "Check the USB cable between the host and the board (short, shielded, away from motor wires) and the host's power supply.")
        }
    }

    // MARK: Jobs

    static func jobTitle(_ end: JobEnd) -> String {
        switch end.cause {
        case .completed: String(localized: "Last print finished")
        case .userCancel: String(localized: "Last print was cancelled")
        case .klipperError: end.isSensorFault
            ? String(localized: "Last print stopped by a sensor glitch")
            : String(localized: "Last print stopped by a Klipper error")
        case .shutdown: String(localized: "Klipper shut down during the last print")
        case .interrupted: String(localized: "Last print was interrupted")
        case .unknown: String(localized: "Last print ended early")
        case .inProgress: String(localized: "Printing")
        }
    }

    /// A few words for a job list.
    static func cause(_ end: JobEnd) -> String {
        switch end.cause {
        case .completed: String(localized: "Finished")
        case .userCancel: String(localized: "Cancelled")
        case .klipperError(let message, _, _): String(localized: "Stopped: \(firstLine(message))")
        case .shutdown(let reason): reason.isEmpty ? String(localized: "Klipper shut down") : String(localized: "Shut down: \(reason)")
        case .interrupted: String(localized: "Interrupted")
        case .unknown: end.state == .cancelled ? String(localized: "Cancelled, cause not in the logs") : String(localized: "Failed, cause not in the logs")
        case .inProgress: String(localized: "Printing")
        }
    }

    /// The whole story of how a job ended, in sentences.
    static func story(_ end: JobEnd) -> String {
        let after = end.printingTime.map { " " + String(localized: "after \(duration($0))") } ?? ""
        switch end.cause {
        case .completed:
            return String(localized: "\(end.file) finished\(after).")
        case .userCancel(let at):
            if let at {
                return String(localized: "\(end.file) was cancelled\(after): a cancel was requested at \(at.formatted(date: .omitted, time: .shortened)), from an app, the web interface or the printer's screen.")
            }
            return String(localized: "\(end.file) was cancelled\(after) by a cancel request.")
        case .klipperError(let message, _, let onError):
            var text = String(localized: "Klipper stopped \(end.file)\(after) with “\(firstLine(message))”.")
            if let glitch = end.precedingGlitch {
                let power = (glitch.power ?? 0) >= 0.99 ? " " + String(localized: "with the heater at full power") : ""
                text += " " + String(localized: "Just before, the \(heater(glitch.role, capitalized: false)) reading went from \(celsius(glitch.from)) to \(celsius(glitch.to)) in \(seconds(glitch.interval))\(power), with its target at \(celsius(glitch.target)).")
                if end.isSensorFault {
                    text += " " + String(localized: "A heater can't change that fast: the reading was wrong, not the temperature.")
                }
            }
            if let onError {
                text += " " + String(localized: "The printer's error handler (\(onError)) then cancelled the job, so the history shows it as cancelled.")
            }
            return text
        case .shutdown(let reason):
            return reason.isEmpty
                ? String(localized: "Klipper shut down while printing \(end.file)\(after).")
                : String(localized: "Klipper shut down while printing \(end.file)\(after): “\(reason)”.")
        case .interrupted:
            return String(localized: "\(end.file) stopped\(after) when the printer's host lost Klipper or restarted.")
        case .unknown:
            return String(localized: "\(end.file) ended early\(after). The logs that would say why have been rotated away or weren't read.")
        case .inProgress:
            return String(localized: "\(end.file) is printing.")
        }
    }

    static func nextStep(_ end: JobEnd) -> String? {
        switch end.cause {
        case .klipperError(_, let kind, _):
            if end.isSensorFault { return sensorAdvice(end.precedingGlitch?.role ?? .nozzle(0)) }
            switch kind {
            case .minExtrudeTemp: return String(localized: "The hotend was below the minimum extrusion temperature. Check the heater, the fan duct and the print temperature.")
            case .heaterNotHeating: return String(localized: "Check the heater cartridge and that the thermistor sits fully in the block, then re-run PID tuning.")
            case .sensorOutOfRange: return sensorAdvice(.nozzle(0))
            case .moveOutOfRange: return String(localized: "Check that the file was sliced for this printer's bed.")
            case .mcu: return String(localized: "Check the USB cable and the host's power supply.")
            case .other: return nil
            }
        case .shutdown(let reason):
            if reason.contains("Lost communication") { return String(localized: "Check the USB cable and the host's power supply, then restart the firmware.") }
            if reason.contains("Timer too close") { return String(localized: "The host fell behind: keep other work off it while printing, then restart the firmware.") }
            return String(localized: "Fix the cause, then restart the firmware.")
        default:
            return nil
        }
    }

    // MARK: Preflight

    static func concern(_ concern: PreflightConcern) -> String {
        switch concern {
        case .lastJobEndedBySensorFault(let role):
            String(localized: "The last print stopped because the \(heater(role ?? .nozzle(0), capitalized: false)) reading glitched. Fix the sensor before a long print.")
        case .sensorGlitching(let role, let count):
            String(localized: "The \(heater(role, capitalized: false)) reading jumped \(count) times in the printer's log.")
        case .connectionUnstable:
            String(localized: "The printer's log shows its controller board link failing.")
        }
    }

    // MARK: Pieces

    static func heater(_ role: HeaterRole, capitalized: Bool = true) -> String {
        switch role {
        case .nozzle(let n): n == 0
            ? (capitalized ? String(localized: "Hotend") : String(localized: "hotend"))
            : (capitalized ? String(localized: "Hotend \(n + 1)") : String(localized: "hotend \(n + 1)"))
        case .bed: capitalized ? String(localized: "Bed") : String(localized: "bed")
        case .chamber: capitalized ? String(localized: "Chamber") : String(localized: "chamber")
        case .other(let name): name.replacingOccurrences(of: "_", with: " ")
        }
    }

    static func sensorAdvice(_ role: HeaterRole) -> String {
        String(localized: "Check the \(heater(role, capitalized: false)) thermistor: with the printer off, reseat its connector on the board and look for a pinched or broken wire, then re-run PID tuning. Keep prints short until the glitches stop.")
    }

    static func celsius(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(0))))°C"
    }

    static func seconds(_ value: Double) -> String {
        Duration.seconds(value).formatted(.units(allowed: [.seconds], width: .abbreviated, fractionalPart: .hide))
    }

    static func duration(_ value: TimeInterval) -> String {
        Duration.seconds(value).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    static func firstLine(_ message: String) -> String {
        message.split(separator: "\n").first.map(String.init) ?? message
    }
}
