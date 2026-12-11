// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What Moonraker wrote in `moonraker.log` that the checks use: job starts, cancel
/// requests and Klippy's connection. Moonraker stamps lines with the host's local time and
/// no zone, so times here are "naive" (the local clock read as if it were UTC); the
/// doctor works out the zone from job starts it can match to the history.
public struct MoonrakerLog: Sendable {
    public enum Event: Sendable, Equatable {
        /// `Requesting job cancel...`: a client asked Moonraker to cancel the print.
        case cancelRequested
        /// `Requesting Job Start, filename = …`.
        case startRequested(file: String)
        /// `Job Started: …`.
        case jobStarted(file: String)
        /// `Requesting job pause...`.
        case pauseRequested
        /// `Klippy Connection Removed`: Klipper went away (a restart, a crash).
        case klippyDisconnected
        case klippyReady
    }

    public struct Entry: Sendable, Equatable {
        public var line: Int
        /// The local clock, read as if it were UTC (seconds since 1970).
        public var naiveTime: Double
        public var event: Event
    }

    public let document: LogDocument
    public private(set) var entries: [Entry] = []

    public init(_ document: LogDocument) {
        self.document = document
        for (index, line) in document.lines.enumerated() {
            guard let time = Self.naiveTime(line), let dash = line.range(of: "] - ") else { continue }
            let message = line[dash.upperBound...]
            let event: Event? = if message.hasPrefix("Requesting job cancel") { .cancelRequested }
                else if message.hasPrefix("Requesting job pause") { .pauseRequested }
                else if message.hasPrefix("Requesting Job Start, filename = ") {
                    .startRequested(file: String(message.dropFirst("Requesting Job Start, filename = ".count)))
                } else if message.hasPrefix("Job Started: ") {
                    .jobStarted(file: String(message.dropFirst("Job Started: ".count)))
                } else if message.hasPrefix("Klippy Connection Removed") { .klippyDisconnected }
                else if message.hasPrefix("Klippy ready") { .klippyReady }
                else { nil }
            if let event { entries.append(Entry(line: index + 1, naiveTime: time, event: event)) }
        }
    }

    /// `2026-12-10 07:24:30,664 [...]` → seconds since 1970, reading the clock as UTC.
    static func naiveTime(_ line: String) -> Double? {
        let bytes = Array(line.utf8.prefix(23))
        guard bytes.count == 23, bytes[4] == 0x2D, bytes[7] == 0x2D, bytes[10] == 0x20, bytes[13] == 0x3A, bytes[16] == 0x3A,
              bytes[19] == 0x2C || bytes[19] == 0x2E else { return nil }
        func number(_ range: Range<Int>) -> Int? {
            var value = 0
            for b in bytes[range] {
                guard b >= 0x30, b <= 0x39 else { return nil }
                value = value * 10 + Int(b - 0x30)
            }
            return value
        }
        guard let year = number(0..<4), let month = number(5..<7), let day = number(8..<10),
              let hour = number(11..<13), let minute = number(14..<16), let second = number(17..<19), let millis = number(20..<23),
              (1...12).contains(month), (1...31).contains(day)
        else { return nil }
        let days = daysFromCivil(year: year, month: month, day: day)
        return Double(days * 86_400 + hour * 3600 + minute * 60 + second) + Double(millis) / 1000
    }

    /// Days since 1970-01-01 in the proleptic Gregorian calendar (Howard Hinnant's algorithm).
    static func daysFromCivil(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }
}
