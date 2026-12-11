// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What Klipper wrote in `klippy.log`, read into records: the once-a-second `Stats`
/// lines, the print and shutdown events, and the config it started with. Klipper writes
/// no timestamps except the monotonic clock in `Stats` lines and the wall clock in
/// `Start printer at …`, so wall-clock times come from that anchor (`unixTime(at:)`).
public struct KlipperLog: Sendable {
    /// One `Stats <monotonic>: …` line, split into its objects: `extruder: target=200
    /// temp=199.8 pwm=0.45` becomes `sections["extruder"] = ["target": 200, …]`.
    public struct Stats: Sendable, Equatable {
        public var line: Int
        /// Klipper's monotonic clock, seconds.
        public var time: Double
        public var sections: [String: [String: Double]]
    }

    public enum Event: Sendable, Equatable {
        /// `Start printer at <date> (<unix> <monotonic>)`: Klipper (re)started.
        case printerStart(line: Int, unix: Double, monotonic: Double)
        /// `Starting SD card print (position 0)`.
        case printStarted(line: Int)
        /// `Finished SD card print`: the file ran to its end.
        case printFinished(line: Int)
        /// `Exiting SD card print (position N)`: the print stopped, for whatever reason.
        case printExited(line: Int)
        /// `Transition to shutdown state: <reason>`.
        case shutdown(line: Int, reason: String)
        /// `MCU 'mcu' shutdown: <reason>` (`Timer too close`, `ADC out of range`…).
        case mcuShutdown(line: Int, mcu: String, reason: String)
        /// `Lost communication with MCU 'mcu'`.
        case lostCommunication(line: Int, mcu: String)
        /// `Timeout with MCU 'mcu' (eventtime=…)`.
        case mcuTimeout(line: Int, mcu: String)
        /// A line saying `Timer too close` or `Rescheduled timer in the past` outside a shutdown line.
        case timerTooClose(line: Int)
        /// `Unknown command:"M900"`.
        case unknownCommand(line: Int, command: String)
    }

    /// A print as the log shows it: from `Starting SD card print` to `Exiting SD card print`.
    public struct Print: Sendable, Equatable {
        public var startLine: Int?
        public var exitLine: Int?
        public var finishedLine: Int?
        /// Monotonic seconds, from the nearest `Stats` lines.
        public var startTime: Double?
        public var endTime: Double?
        /// The lines Klipper wrote just before `Exiting SD card print` that aren't stats or
        /// known events: the error that stopped it, when one did.
        public var messageLines: ClosedRange<Int>?
        public var message: String?
        /// A shutdown while it ran.
        public var shutdown: (line: Int, reason: String)?
        /// Klipper restarted before the print exited.
        public var interruptedByRestart: Bool

        public static func == (a: Print, b: Print) -> Bool {
            a.startLine == b.startLine && a.exitLine == b.exitLine && a.finishedLine == b.finishedLine
                && a.messageLines == b.messageLines && a.message == b.message
                && a.shutdown?.line == b.shutdown?.line && a.interruptedByRestart == b.interruptedByRestart
        }
    }

    public let document: LogDocument
    public private(set) var stats: [Stats] = []
    public private(set) var events: [Event] = []
    public private(set) var prints: [Print] = []
    /// `[virtual_sdcard] on_error_gcode`, from the config Klipper logged at start.
    public private(set) var onErrorGCode: String?
    /// For each line, the monotonic time of the nearest `Stats` line at or before it.
    private var timeAtLine: [Double?] = []
    /// Monotonic → Unix offsets, one per run of non-decreasing monotonic time (a boot),
    /// keyed by the line where that run starts.
    private var offsets: [(fromLine: Int, offset: Double?)] = []

    public init(_ document: LogDocument) {
        self.document = document
        parse()
    }

    // MARK: Time

    /// Klipper's monotonic time at a line: the last `Stats` time at or before it.
    public func monotonicTime(at line: Int) -> Double? {
        timeAtLine.indices.contains(line - 1) ? timeAtLine[line - 1] : nil
    }

    /// Wall-clock time at a line, when a `Start printer at` line from the same boot is in the log.
    public func unixTime(at line: Int) -> Double? {
        guard let mono = monotonicTime(at: line) else { return nil }
        return unixTime(monotonic: mono, at: line)
    }

    public func unixTime(monotonic: Double, at line: Int) -> Double? {
        guard let segment = offsets.last(where: { $0.fromLine <= line }), let offset = segment.offset else { return nil }
        return monotonic + offset
    }

    /// The first and last wall-clock times the log covers, where it can tell.
    public var timeSpan: ClosedRange<Double>? {
        guard let first = stats.first, let last = stats.last,
              let a = unixTime(monotonic: first.time, at: first.line), let b = unixTime(monotonic: last.time, at: last.line), a <= b
        else { return nil }
        return a...b
    }

    // MARK: Parsing

    private mutating func parse() {
        var lastTime: Double?
        var openPrint: Print?
        var inConfig = false
        var inVirtualSDCard = false
        var bootStarts: [Int] = [1]
        var anchors: [(line: Int, offset: Double)] = []
        var lastMonotonic: Double?

        timeAtLine.reserveCapacity(document.lines.count)
        for (index, line) in document.lines.enumerated() {
            let number = index + 1
            if line.hasPrefix("Stats "), let record = Self.parseStats(line, number: number) {
                if let previous = lastMonotonic, record.time + 1 < previous { bootStarts.append(number) }
                lastMonotonic = record.time
                lastTime = record.time
                stats.append(record)
                timeAtLine.append(lastTime)
                continue
            }
            timeAtLine.append(lastTime)

            if line.hasPrefix("===== Config file") { inConfig = true; continue }
            if inConfig {
                if line.hasPrefix("=======================") { inConfig = false; inVirtualSDCard = false; continue }
                if line.hasPrefix("[") { inVirtualSDCard = line.hasPrefix("[virtual_sdcard]"); continue }
                if inVirtualSDCard, let value = Self.configValue(line, key: "on_error_gcode") {
                    onErrorGCode = value.isEmpty ? nil : value
                }
                continue
            }

            if line.hasPrefix("Start printer at "), let anchor = Self.parseStart(line) {
                events.append(.printerStart(line: number, unix: anchor.unix, monotonic: anchor.monotonic))
                anchors.append((number, anchor.unix - anchor.monotonic))
                if let previous = lastMonotonic, anchor.monotonic + 1 < previous { bootStarts.append(number) }
                lastMonotonic = anchor.monotonic
                if var open = openPrint {
                    open.interruptedByRestart = true
                    prints.append(open)
                    openPrint = nil
                }
            } else if line.hasPrefix("Starting SD card print") {
                if let open = openPrint { prints.append(open) }
                openPrint = Print(startLine: number, startTime: lastTime, interruptedByRestart: false)
                events.append(.printStarted(line: number))
            } else if line.hasPrefix("Finished SD card print") {
                events.append(.printFinished(line: number))
                if openPrint == nil { openPrint = Print(interruptedByRestart: false) }
                openPrint?.finishedLine = number
            } else if line.hasPrefix("Exiting SD card print") {
                events.append(.printExited(line: number))
                var print = openPrint ?? Print(interruptedByRestart: false)
                print.exitLine = number
                print.endTime = lastTime
                if print.finishedLine == nil, let block = messageBlock(before: number) {
                    print.messageLines = block
                    print.message = document.lines(in: block).joined(separator: "\n")
                }
                prints.append(print)
                openPrint = nil
            } else if line.hasPrefix("Transition to shutdown state:") {
                let reason = String(line.dropFirst("Transition to shutdown state:".count)).trimmingCharacters(in: .whitespaces)
                events.append(.shutdown(line: number, reason: reason))
                if let mcu = Self.quoted(after: "Lost communication with MCU", in: reason) {
                    events.append(.lostCommunication(line: number, mcu: mcu))
                }
                if openPrint != nil, openPrint?.shutdown == nil { openPrint?.shutdown = (number, reason) }
            } else if line.hasPrefix("MCU '"), let (mcu, rest) = Self.mcuPrefix(line), rest.hasPrefix("shutdown:") {
                let reason = String(rest.dropFirst("shutdown:".count)).trimmingCharacters(in: .whitespaces)
                events.append(.mcuShutdown(line: number, mcu: mcu, reason: reason))
                if reason.contains("Timer too close") || reason.contains("Rescheduled timer") { events.append(.timerTooClose(line: number)) }
            } else if line.contains("Lost communication with MCU"), let mcu = Self.quoted(after: "Lost communication with MCU", in: line) {
                events.append(.lostCommunication(line: number, mcu: mcu))
            } else if line.hasPrefix("Timeout with MCU"), let mcu = Self.quoted(after: "Timeout with MCU", in: line) {
                events.append(.mcuTimeout(line: number, mcu: mcu))
            } else if line.contains("Timer too close") || line.contains("Rescheduled timer in the past") {
                events.append(.timerTooClose(line: number))
            } else if line.hasPrefix("Unknown command:") {
                let command = String(line.dropFirst("Unknown command:".count)).trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
                events.append(.unknownCommand(line: number, command: command))
            }
        }
        if let open = openPrint { prints.append(open) }

        offsets = bootStarts.enumerated().map { i, start in
            let end = i + 1 < bootStarts.count ? bootStarts[i + 1] : Int.max
            return (start, anchors.first { $0.line >= start && $0.line < end }?.offset)
        }
    }

    /// The lines just before `line` that aren't stats or known events: what Klipper said
    /// when a print stopped (`Extrude below minimum temp`, …). At most eight lines.
    private func messageBlock(before line: Int) -> ClosedRange<Int>? {
        var first = line
        var current = line - 1
        while current >= 1, line - current <= 8, let text = document.line(current) {
            if text.hasPrefix("Stats ") || text.isEmpty || Self.isKnownEventLine(text) { break }
            first = current
            current -= 1
        }
        return first < line ? first...(line - 1) : nil
    }

    private static func isKnownEventLine(_ text: String) -> Bool {
        ["Starting SD card print", "Finished SD card print", "Exiting SD card print", "Start printer at", "Unknown command:",
         "=====", "webhooks client", "Git version"].contains(where: text.hasPrefix)
    }

    // MARK: Line formats

    static func parseStats(_ line: String, number: Int) -> Stats? {
        // "Stats 56956.6: gcodein=0 mcu: mcu_awake=0.119 … heater_bed: target=65 temp=65.0 pwm=0.292 …"
        let tokens = line.split(separator: " ", omittingEmptySubsequences: true)
        guard tokens.count >= 2, tokens[1].hasSuffix(":"), let time = Double(tokens[1].dropLast()) else { return nil }
        var sections: [String: [String: Double]] = [:]
        var current = ""
        for token in tokens.dropFirst(2) {
            if token.hasSuffix(":"), !token.contains("=") {
                current = String(token.dropLast())
                continue
            }
            guard let equals = token.firstIndex(of: "="), let value = Double(token[token.index(after: equals)...]) else { continue }
            sections[current, default: [:]][String(token[..<equals])] = value
        }
        return Stats(line: number, time: time, sections: sections)
    }

    static func parseStart(_ line: String) -> (unix: Double, monotonic: Double)? {
        // "Start printer at Thu Dec 10 20:09:49 2026 (1796951389.2 88005.5)"
        guard let open = line.lastIndex(of: "("), let close = line.lastIndex(of: ")"), open < close else { return nil }
        let numbers = line[line.index(after: open)..<close].split(separator: " ").compactMap { Double($0) }
        guard numbers.count == 2 else { return nil }
        return (numbers[0], numbers[1])
    }

    static func configValue(_ line: String, key: String) -> String? {
        guard let separator = line.firstIndex(where: { $0 == "=" || $0 == ":" }) else { return nil }
        guard line[..<separator].trimmingCharacters(in: .whitespaces) == key else { return nil }
        return line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
    }

    /// `MCU 'mcu' shutdown: …` → ("mcu", "shutdown: …").
    static func mcuPrefix(_ line: String) -> (String, String)? {
        guard let name = quoted(after: "MCU", in: line), let close = line.range(of: "'\(name)'")?.upperBound else { return nil }
        return (name, line[close...].trimmingCharacters(in: .whitespaces))
    }

    /// The first `'…'` after `marker`.
    static func quoted(after marker: String, in line: String) -> String? {
        guard let start = line.range(of: marker)?.upperBound, let open = line[start...].firstIndex(of: "'") else { return nil }
        let rest = line[line.index(after: open)...]
        guard let close = rest.firstIndex(of: "'") else { return nil }
        return String(rest[..<close])
    }
}
