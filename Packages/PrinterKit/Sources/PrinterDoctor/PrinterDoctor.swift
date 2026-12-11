// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// The printer doctor's checks (forge D-50): deterministic rules over the job history and
/// the host's logs that say what ended a job, whether a heater's reading glitches or
/// swings, and whether a controller board's link is in trouble. No AI: the same logs give
/// the same findings every time. Reads only; it never changes the printer.
public struct PrinterDoctor: Sendable {
    public var heaters = HeaterCheck()
    public var mcu = MCUCheck()
    /// The host's time zone, used for Moonraker's local timestamps when no job start in its
    /// log can be matched to the history.
    public var hostTimeZone: TimeZone
    /// A job end and a log's `Exiting SD card print` match when this close, seconds.
    public var matchWindow: Double = 90

    public init(hostTimeZone: TimeZone = .current) {
        self.hostTimeZone = hostTimeZone
    }

    /// Runs every check. `history` newest first, as `JobHistory` returns it; `logs` in any
    /// order (rotated files are read oldest first).
    public func diagnose(history: [JobRecord], logs: [LogDocument], at now: Date = Date()) -> Diagnosis {
        let klipper = logs.filter { $0.source == .klipper }.sorted(by: Self.oldestFirst).map(KlipperLog.init)
        let moonraker = logs.filter { $0.source == .moonraker }.sorted(by: Self.oldestFirst).map(MoonrakerLog.init)

        var glitchesByLog: [String: [HeaterGlitch]] = [:]
        for log in klipper { glitchesByLog[log.document.name] = heaters.glitches(in: log) }
        let allGlitches = klipper.flatMap { glitchesByLog[$0.document.name] ?? [] }

        let offset = moonrakerOffset(moonraker, history: history)
        var matched = Set<String>()   // "<file>#<exit line>" already given to a job
        let jobs = history.map { job in
            jobEnd(for: job, klipper: klipper, glitches: glitchesByLog, moonraker: moonraker, offset: offset, matched: &matched, now: now)
        }

        var findings: [Finding] = []
        var concerns: [PreflightConcern] = []

        // What ended the latest finished job.
        if let last = jobs.first(where: { $0.end.cause != .inProgress }) {
            let severity: Severity = last.end.endedBadly ? .problem : .ok
            findings.append(Finding(id: "job-end:\(last.end.jobID ?? last.end.file)", severity: severity, kind: .jobEnd(last.end), evidence: last.evidence))
            if last.end.isSensorFault { concerns.append(.lastJobEndedBySensorFault(last.end.precedingGlitch?.role)) }
        }

        // Heater glitches.
        let lastEndGlitch = jobs.first(where: { $0.end.cause != .inProgress })?.end.precedingGlitch
        for summary in HeaterCheck.summarize(allGlitches) {
            let endedAJob = lastEndGlitch?.heater == summary.heater
            let severity: Severity = summary.count >= 10 || endedAJob ? .problem : .watch
            let evidence = summary.worst.map { LogRange(source: .klipper, file: $0.file, line: $0.line) }
            findings.append(Finding(id: "heater-glitches:\(summary.heater)", severity: severity, kind: .heaterGlitches(summary), evidence: evidence))
            if severity == .problem { concerns.append(.sensorGlitching(summary.role, count: summary.count)) }
        }

        // Swings around the target.
        for log in klipper {
            for swing in heaters.oscillations(in: log, glitches: glitchesByLog[log.document.name] ?? []) {
                findings.append(Finding(id: "heater-oscillation:\(swing.heater)", severity: .watch, kind: .heaterOscillation(swing),
                                        evidence: [LogRange(source: .klipper, file: swing.file, lines: swing.lines)]))
            }
        }

        // Controller boards.
        var boards: [String: (MCUTiming, [LogRange])] = [:]
        for log in klipper {
            let result = mcu.run(on: log)
            for timing in result.timing {
                let lines = Array(Set(result.evidence[timing.mcu] ?? []))
                let ranges = lines.map { LogRange(source: .klipper, file: log.document.name, line: $0) }
                if let existing = boards[timing.mcu] {
                    boards[timing.mcu] = (Self.merge(existing.0, timing), existing.1 + ranges)
                } else {
                    boards[timing.mcu] = (timing, ranges)
                }
            }
        }
        for (name, (timing, ranges)) in boards.sorted(by: { $0.key < $1.key }) {
            let severity = MCUCheck.severity(timing)
            guard severity > .ok else { continue }
            // Shutdown and lost-link lines first; resend lines after.
            let ordered = ranges.sorted { a, b in
                let aStats = Self.isStats(a, in: klipper), bStats = Self.isStats(b, in: klipper)
                return aStats == bStats ? a.lines.lowerBound > b.lines.lowerBound : !aStats
            }
            findings.append(Finding(id: "mcu:\(name)", severity: severity, kind: .mcuTiming(timing), evidence: Array(ordered.prefix(20))))
            if severity == .problem { concerns.append(.connectionUnstable) }
        }

        return Diagnosis(
            findings: findings.sorted { $0.severity > $1.severity },
            jobs: jobs.map(\.end),
            jobEvidence: Dictionary(jobs.compactMap { j in j.end.jobID.map { ($0, j.evidence) } }, uniquingKeysWith: { a, _ in a }),
            concerns: concerns,
            logs: logs.map(\.name),
            generatedAt: now
        )
    }

    // MARK: Job end

    private func jobEnd(
        for job: JobRecord, klipper: [KlipperLog], glitches: [String: [HeaterGlitch]], moonraker: [MoonrakerLog],
        offset: Double?, matched: inout Set<String>, now: Date
    ) -> (end: JobEnd, evidence: [LogRange]) {
        var end = JobEnd(jobID: job.id, file: job.file, state: job.state, started: job.started, ended: job.ended,
                         printingTime: job.printingTime, cause: .unknown, precedingGlitch: nil, foundInLogs: false)
        if job.state == .printing {
            end.cause = .inProgress
            return (end, [])
        }
        var evidence: [LogRange] = []

        // The log's print for this job, by when it exited.
        var found: (log: KlipperLog, print: KlipperLog.Print)?
        if let ended = job.ended?.timeIntervalSince1970 {
            search: for log in klipper.reversed() {
                for print in log.prints.reversed() {
                    guard let exit = print.exitLine ?? print.finishedLine, !matched.contains("\(log.document.name)#\(exit)"),
                          let unix = log.unixTime(at: exit), abs(unix - ended) <= matchWindow else { continue }
                    found = (log, print)
                    matched.insert("\(log.document.name)#\(exit)")
                    break search
                }
            }
        }
        end.foundInLogs = found != nil

        // A cancel request in Moonraker's log while it ran.
        var cancel: (log: MoonrakerLog, entry: MoonrakerLog.Entry, at: Date)?
        if let offset, let started = job.started?.timeIntervalSince1970 {
            let ended = job.ended?.timeIntervalSince1970 ?? now.timeIntervalSince1970
            for log in moonraker {
                for entry in log.entries where entry.event == .cancelRequested {
                    let at = entry.naiveTime - offset
                    if at >= started - 5, at <= ended + 5 { cancel = (log, entry, Date(timeIntervalSince1970: at)) }
                }
            }
        }

        if let (log, print) = found {
            let file = log.document.name
            if let exit = print.exitLine, let mono = log.monotonicTime(at: exit) {
                end.precedingGlitch = (glitches[file] ?? []).last { g in
                    guard g.line <= exit, let t = log.monotonicTime(at: g.line) else { return false }
                    return mono - t <= 60
                }
            }
            let messageCounts = job.state == .error || (job.state == .cancelled && log.onErrorGCode != nil)
            if job.state == .complete {
                end.cause = .completed
                if let line = print.finishedLine { evidence.append(LogRange(source: .klipper, file: file, line: line)) }
            } else if let shutdown = print.shutdown {
                end.cause = .shutdown(reason: shutdown.reason)
                evidence.append(LogRange(source: .klipper, file: file, line: shutdown.line))
            } else if let message = print.message, let lines = print.messageLines,
                      KlipperErrorKind(message: message) != .other || (messageCounts && cancel == nil) {
                end.cause = .klipperError(message: message, kind: KlipperErrorKind(message: message),
                                          onErrorGCode: job.state == .cancelled ? log.onErrorGCode : nil)
                evidence.append(LogRange(source: .klipper, file: file, lines: lines))
            } else if let cancel {
                end.cause = .userCancel(requestedAt: cancel.at)
                evidence.append(LogRange(source: .moonraker, file: cancel.log.document.name, line: cancel.entry.line))
            } else if print.interruptedByRestart {
                end.cause = .interrupted(hostStatus: job.hostStatus)
            }
            if let glitch = end.precedingGlitch, case .klipperError = end.cause {
                evidence.append(LogRange(source: .klipper, file: glitch.file, line: glitch.line))
            }
            if let exit = print.exitLine { evidence.append(LogRange(source: .klipper, file: file, line: exit)) }
        }

        if end.cause == .unknown {
            switch job.state {
            case .complete: end.cause = .completed
            case .cancelled where cancel != nil:
                end.cause = .userCancel(requestedAt: cancel?.at)
                if let cancel { evidence.append(LogRange(source: .moonraker, file: cancel.log.document.name, line: cancel.entry.line)) }
            default:
                switch job.hostStatus {
                case "klippy_shutdown": end.cause = .shutdown(reason: "")
                case "klippy_disconnect", "server_exit", "interrupted": end.cause = .interrupted(hostStatus: job.hostStatus)
                default: break
                }
            }
        }
        return (end, evidence)
    }

    /// Moonraker's clock minus UTC, from `Job Started` lines matched to the history by file
    /// and time (to the nearest 15 minutes, as time zones go).
    func moonrakerOffset(_ logs: [MoonrakerLog], history: [JobRecord]) -> Double? {
        var votes: [Double: Int] = [:]
        for log in logs {
            for entry in log.entries {
                guard case .jobStarted(let file) = entry.event else { continue }
                for job in history where job.file == file {
                    guard let started = job.started?.timeIntervalSince1970 else { continue }
                    let candidate = entry.naiveTime - started
                    let rounded = (candidate / 900).rounded() * 900
                    if abs(candidate - rounded) < 120, abs(rounded) <= 14 * 3600 { votes[rounded, default: 0] += 1 }
                }
            }
        }
        if let best = votes.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }) { return best.key }
        guard !logs.isEmpty else { return nil }
        let reference = history.first?.started ?? Date()
        return Double(hostTimeZone.secondsFromGMT(for: reference))
    }

    // MARK: Helpers

    private static func oldestFirst(_ a: LogDocument, _ b: LogDocument) -> Bool {
        // The current file has no date suffix; rotated ones sort by it.
        let aCurrent = !a.name.contains(".log."), bCurrent = !b.name.contains(".log.")
        if aCurrent != bCurrent { return bCurrent }
        return a.name < b.name
    }

    private static func merge(_ a: MCUTiming, _ b: MCUTiming) -> MCUTiming {
        MCUTiming(mcu: a.mcu, timerTooClose: a.timerTooClose + b.timerTooClose, lostCommunication: a.lostCommunication + b.lostCommunication,
                  timeouts: a.timeouts + b.timeouts, shutdownReasons: a.shutdownReasons + b.shutdownReasons,
                  retransmittedBytes: a.retransmittedBytes + b.retransmittedBytes, retransmitEvents: a.retransmitEvents + b.retransmitEvents,
                  invalidBytes: a.invalidBytes + b.invalidBytes)
    }

    private static func isStats(_ range: LogRange, in logs: [KlipperLog]) -> Bool {
        logs.first { $0.document.name == range.file }?.document.line(range.lines.lowerBound)?.hasPrefix("Stats ") ?? false
    }
}

/// Everything the checks found, for one printer at one time.
public struct Diagnosis: Sendable, Equatable {
    /// Worst first.
    public var findings: [Finding]
    /// One per history job, newest first.
    public var jobs: [JobEnd]
    /// The log lines behind each job's cause, by job id.
    public var jobEvidence: [String: [LogRange]]
    /// What the preflight should warn about (forge D-17).
    public var concerns: [PreflightConcern]
    /// The log files read.
    public var logs: [String]
    public var generatedAt: Date

    public init(findings: [Finding], jobs: [JobEnd], jobEvidence: [String: [LogRange]] = [:], concerns: [PreflightConcern] = [],
                logs: [String] = [], generatedAt: Date = Date()) {
        self.findings = findings
        self.jobs = jobs
        self.jobEvidence = jobEvidence
        self.concerns = concerns
        self.logs = logs
        self.generatedAt = generatedAt
    }

    /// The printer's health: the worst finding.
    public var health: Severity { findings.map(\.severity).max() ?? .ok }

    /// The latest job that isn't still printing.
    public var lastJob: JobEnd? { jobs.first { $0.cause != .inProgress } }

    /// The findings worth showing (everything above `ok`).
    public var concernsFound: [Finding] { findings.filter { $0.severity > .ok } }

    public func job(id: String) -> JobEnd? { jobs.first { $0.jobID == id } }
}
