// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// How much a finding matters. The printer's health is the worst of its findings.
public enum Severity: Int, Sendable, Hashable, Comparable, Codable, CaseIterable {
    /// Nothing to do.
    case ok
    /// Worth a look before a long print.
    case watch
    /// Fix before printing again.
    case problem

    public static func < (a: Severity, b: Severity) -> Bool { a.rawValue < b.rawValue }
}

/// One thing the checks found, with the log lines that show it. Findings carry facts, not
/// sentences: each app words them in its own strings.
public struct Finding: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        /// What ended the latest job.
        case jobEnd(JobEnd)
        /// A heater's reading jumped while its target held.
        case heaterGlitches(HeaterGlitches)
        /// A heater swings around its target.
        case heaterOscillation(HeaterOscillation)
        /// A controller board's timing or link trouble.
        case mcuTiming(MCUTiming)
    }

    /// Stable across runs over the same logs: the kind and its subject.
    public var id: String
    public var severity: Severity
    public var kind: Kind
    /// Where it shows, most telling first.
    public var evidence: [LogRange]

    public init(id: String, severity: Severity, kind: Kind, evidence: [LogRange]) {
        self.id = id
        self.severity = severity
        self.kind = kind
        self.evidence = evidence
    }
}

// MARK: - Job end

/// How a job ended, and why, as far as the history and logs tell.
public struct JobEnd: Sendable, Equatable {
    public enum Cause: Sendable, Equatable {
        /// The file ran to its end.
        case completed
        /// Someone asked for a cancel (an app, the web interface, the screen).
        case userCancel(requestedAt: Date?)
        /// Klipper raised an error and stopped the print. With `onErrorGCode`, that macro
        /// ran next (the job then shows as cancelled in the history).
        case klipperError(message: String, kind: KlipperErrorKind, onErrorGCode: String?)
        /// Klipper shut down (an MCU fault, a heater check) while printing.
        case shutdown(reason: String)
        /// The host lost Klipper or restarted mid-print (Moonraker's `klippy_disconnect`,
        /// `server_exit`, `interrupted`, or a restart in the log).
        case interrupted(hostStatus: String?)
        /// Cancelled or failed, and the logs that would say why aren't there (rotated
        /// away, or another host).
        case unknown
        /// Still printing.
        case inProgress
    }

    public var jobID: String?
    public var file: String
    public var state: JobState
    public var started: Date?
    public var ended: Date?
    /// Seconds actually printing.
    public var printingTime: TimeInterval?
    public var cause: Cause
    /// A heater glitch in the minute before it ended.
    public var precedingGlitch: HeaterGlitch?
    /// The log lines for this job were found (by time).
    public var foundInLogs: Bool

    /// The print stopped because a temperature reading was wrong, not because anything
    /// was cold: an out-of-range sensor, or a heating error right after a glitch.
    public var isSensorFault: Bool {
        guard case .klipperError(_, let kind, _) = cause else {
            if case .shutdown(let reason) = cause { return KlipperErrorKind(message: reason) == .sensorOutOfRange }
            return false
        }
        switch kind {
        case .sensorOutOfRange: return true
        case .minExtrudeTemp, .heaterNotHeating: return precedingGlitch != nil
        default: return false
        }
    }

    /// Ended by a fault rather than finishing or being cancelled.
    public var endedBadly: Bool {
        switch cause {
        case .klipperError, .shutdown, .interrupted: true
        default: false
        }
    }
}

/// The Klipper errors the checks know by their message.
public enum KlipperErrorKind: String, Sendable, Hashable, Codable, CaseIterable {
    /// `Extrude below minimum temp` (`min_extrude_temp`).
    case minExtrudeTemp
    /// `Heater … not heating at expected rate` (`verify_heater`).
    case heaterNotHeating
    /// `ADC out of range`: a thermistor reading outside its limits (a short or open wire).
    case sensorOutOfRange
    /// `Move out of range`.
    case moveOutOfRange
    /// `Timer too close`, `Lost communication`: the controller link.
    case mcu
    case other

    public init(message: String) {
        self = Self.allCases.first { kind in kind.markers.contains { message.contains($0) } } ?? .other
    }

    var markers: [String] {
        switch self {
        case .minExtrudeTemp: ["Extrude below minimum temp"]
        case .heaterNotHeating: ["not heating at expected rate", "Heater extruder not heating", "Heater heater_bed not heating"]
        case .sensorOutOfRange: ["ADC out of range"]
        case .moveOutOfRange: ["Move out of range", "Move exceeds maximum extrusion"]
        case .mcu: ["Timer too close", "Lost communication with MCU", "Rescheduled timer in the past"]
        case .other: []
        }
    }

    static func isKnownError(_ line: String) -> Bool {
        allCases.contains { kind in kind.markers.contains { line.contains($0) } }
    }
}

// MARK: - Heaters

/// One sudden jump in a heater's reading between two `Stats` lines while its target held.
public struct HeaterGlitch: Sendable, Equatable {
    /// Klipper's name: `extruder`, `heater_bed`.
    public var heater: String
    public var role: HeaterRole
    public var file: String
    /// The line with the jumped reading.
    public var line: Int
    public var time: Date?
    public var target: Double
    /// °C before and after.
    public var from: Double
    public var to: Double
    /// Seconds between the two readings.
    public var interval: Double
    /// Heater power 0…1 at the jumped reading: full power while the reading falls means
    /// the heater wasn't losing heat; the sensor was wrong.
    public var power: Double?

    public var change: Double { to - from }
    public var isDrop: Bool { change < 0 }
}

/// Every glitch of one heater in the logs read.
public struct HeaterGlitches: Sendable, Equatable {
    public var heater: String
    public var role: HeaterRole
    public var drops: Int
    public var spikes: Int
    /// The biggest jumps, largest first (at most five).
    public var worst: [HeaterGlitch]
    /// The median reading a drop lands on: glitches that land in one narrow band point to
    /// a wire or connector rather than noise.
    public var typicalLanding: Double?
    /// Drops with the heater at full power.
    public var dropsAtFullPower: Int
    public var first: HeaterGlitch
    public var last: HeaterGlitch

    public var count: Int { drops + spikes }
}

/// A heater swinging around its target while the target held.
public struct HeaterOscillation: Sendable, Equatable {
    public var heater: String
    public var role: HeaterRole
    public var target: Double
    /// Full swings (above `target + band`, below `target − band`, back).
    public var cycles: Int
    /// The largest distance from the target, °C.
    public var amplitude: Double
    /// Minutes the target held over the stretch with the most swings.
    public var minutes: Double
    public var file: String
    public var lines: ClosedRange<Int>
}

// MARK: - MCU

/// Trouble between Klipper and one controller board.
public struct MCUTiming: Sendable, Equatable {
    /// Klipper's name for the board: `mcu`, `rpi`, `toolhead`.
    public var mcu: String
    /// `Timer too close` / `Rescheduled timer in the past`: the host fell behind.
    public var timerTooClose: Int
    /// `Lost communication with MCU`.
    public var lostCommunication: Int
    /// `Timeout with MCU`.
    public var timeouts: Int
    /// `MCU '…' shutdown: …` reasons, in order.
    public var shutdownReasons: [String]
    /// Bytes resent over the serial or USB link after start-up.
    public var retransmittedBytes: Int
    /// Seconds (`Stats` lines) in which bytes were resent.
    public var retransmitEvents: Int
    /// Corrupt bytes received.
    public var invalidBytes: Int
}
