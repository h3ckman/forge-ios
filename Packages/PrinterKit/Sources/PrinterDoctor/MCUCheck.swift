// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The link between Klipper and its controller boards: `Timer too close` (the host fell
/// behind), lost communication, timeouts, and bytes resent over the serial or USB link
/// (`bytes_retransmit` in `Stats`, a counter that restarts with Klipper).
public struct MCUCheck: Sendable {
    /// Resends in the first `Stats` lines after Klipper starts are normal; skip this many.
    public var startupSamples = 5

    public init() {}

    public struct Result: Sendable {
        public var timing: [MCUTiming]
        /// Lines that show it, per board.
        public var evidence: [String: [Int]]
    }

    public func run(on log: KlipperLog) -> Result {
        var boards: [String: MCUTiming] = [:]
        var evidence: [String: [Int]] = [:]
        func board(_ name: String) -> MCUTiming {
            boards[name] ?? MCUTiming(mcu: name, timerTooClose: 0, lostCommunication: 0, timeouts: 0, shutdownReasons: [],
                                      retransmittedBytes: 0, retransmitEvents: 0, invalidBytes: 0)
        }

        // Counters, per board: resend growth after start-up.
        var last: [String: (retransmit: Double, invalid: Double, sequence: Double, samples: Int)] = [:]
        let restarts = log.events.compactMap { if case .printerStart(let line, _, _) = $0 { line } else { nil } }
        var nextRestart = 0
        for stats in log.stats {
            // Klipper restarted: every counter starts again.
            while nextRestart < restarts.count, restarts[nextRestart] < stats.line {
                last = [:]
                nextRestart += 1
            }
            for (name, values) in stats.sections {
                guard let retransmit = values["bytes_retransmit"] else { continue }
                let invalid = values["bytes_invalid"] ?? 0
                let sequence = values["send_seq"] ?? 0
                guard let previous = last[name], retransmit >= previous.retransmit, sequence >= previous.sequence else {
                    last[name] = (retransmit, invalid, sequence, 1)   // first sample, or Klipper restarted
                    continue
                }
                let samples = previous.samples + 1
                last[name] = (retransmit, invalid, sequence, samples)
                guard samples > startupSamples else { continue }
                var timing = board(name)
                let grew = Int(retransmit - previous.retransmit)
                if grew > 0 {
                    timing.retransmittedBytes += grew
                    timing.retransmitEvents += 1
                    evidence[name, default: []].append(stats.line)
                }
                if invalid > previous.invalid {
                    timing.invalidBytes += Int(invalid - previous.invalid)
                    evidence[name, default: []].append(stats.line)
                }
                boards[name] = timing
            }
        }

        // Events. A board named only in a timer line is the main `mcu`.
        for event in log.events {
            switch event {
            case .mcuShutdown(let line, let mcu, let reason):
                var timing = board(mcu)
                timing.shutdownReasons.append(reason)
                boards[mcu] = timing
                evidence[mcu, default: []].append(line)
            case .lostCommunication(let line, let mcu):
                var timing = board(mcu)
                timing.lostCommunication += 1
                boards[mcu] = timing
                evidence[mcu, default: []].append(line)
            case .mcuTimeout(let line, let mcu):
                var timing = board(mcu)
                timing.timeouts += 1
                boards[mcu] = timing
                evidence[mcu, default: []].append(line)
            case .timerTooClose(let line):
                let mcu = KlipperLog.mcuPrefix(log.document.line(line) ?? "")?.0 ?? "mcu"
                var timing = board(mcu)
                timing.timerTooClose += 1
                boards[mcu] = timing
                evidence[mcu, default: []].append(line)
            default:
                continue
            }
        }
        return Result(timing: boards.values.sorted { $0.mcu < $1.mcu }, evidence: evidence)
    }

    /// Severity for one board: any fault that stops Klipper is a problem; repeated resends
    /// are worth watching (a cable, USB power, interference).
    public static func severity(_ timing: MCUTiming) -> Severity {
        if timing.timerTooClose > 0 || timing.lostCommunication > 0 || !timing.shutdownReasons.isEmpty { return .problem }
        if timing.retransmitEvents >= 5 || timing.invalidBytes > 0 || timing.timeouts > 0 { return .watch }
        return .ok
    }
}
