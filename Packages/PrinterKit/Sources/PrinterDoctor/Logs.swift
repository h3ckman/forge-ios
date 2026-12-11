// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Whose log a file is.
public enum LogSource: String, Sendable, Hashable, Codable, CaseIterable {
    /// Klipper's `klippy.log`.
    case klipper
    /// Moonraker's `moonraker.log`.
    case moonraker

    /// `klippy.log`, `klippy.log.2026-12-09` → `.klipper`; anything else unknown → nil.
    public init?(fileName: String) {
        let name = fileName.split(separator: "/").last.map(String.init) ?? fileName
        if name.hasPrefix("klippy.log") { self = .klipper }
        else if name.hasPrefix("moonraker.log") { self = .moonraker }
        else { return nil }
    }
}

/// A log file (or the end of one) split into lines. Line numbers are 1-based and count
/// from the first whole line read.
public struct LogDocument: Sendable, Equatable, Identifiable {
    public var source: LogSource
    /// The file's name on the host, e.g. `klippy.log`.
    public var name: String
    public var lines: [String]
    /// Only the end of the file was read, so line 1 isn't the file's first line.
    public var isTail: Bool

    public var id: String { name }

    public init(source: LogSource, name: String, lines: [String], isTail: Bool = false) {
        self.source = source
        self.name = name
        self.lines = lines
        self.isTail = isTail
    }

    /// Splits `text` into lines. A tail starts mid-line, so its first, partial line is dropped.
    public init(source: LogSource, name: String, text: String, isTail: Bool = false) {
        // "\r\n" is one Character in Swift, so it's a separator of its own.
        var lines = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" }).map(String.init)
        if lines.last == "" { lines.removeLast() }
        if isTail, !lines.isEmpty { lines.removeFirst() }
        self.init(source: source, name: name, lines: lines, isTail: isTail)
    }

    /// The line with this 1-based number.
    public func line(_ number: Int) -> String? {
        lines.indices.contains(number - 1) ? lines[number - 1] : nil
    }

    /// The lines of `range`, clamped to the document.
    public func lines(in range: ClosedRange<Int>) -> ArraySlice<String> {
        let lower = max(1, range.lowerBound), upper = min(lines.count, range.upperBound)
        guard lower <= upper else { return [] }
        return lines[(lower - 1)...(upper - 1)]
    }
}

/// Where a finding's evidence is: lines of one log file.
public struct LogRange: Sendable, Hashable, Codable {
    public var source: LogSource
    /// The file's name, as `LogDocument.name`.
    public var file: String
    /// 1-based, inclusive.
    public var lines: ClosedRange<Int>

    public init(source: LogSource, file: String, lines: ClosedRange<Int>) {
        self.source = source
        self.file = file
        self.lines = lines
    }

    public init(source: LogSource, file: String, line: Int) {
        self.init(source: source, file: file, lines: line...line)
    }
}

/// How much a log line matters, for the log viewer's filter. Neither Klipper nor Moonraker
/// writes a level into its log, so this is read from what the line says.
public enum LogLevel: Int, Sendable, Hashable, Comparable, CaseIterable, Codable {
    /// Klipper's once-a-second `Stats` lines.
    case stats
    case info
    case warning
    case error

    public static func < (a: LogLevel, b: LogLevel) -> Bool { a.rawValue < b.rawValue }

    /// The level of one line.
    public static func of(_ line: String, source: LogSource) -> LogLevel {
        switch source {
        case .klipper:
            if line.hasPrefix("Stats ") { return .stats }
            if KlipperErrorKind.isKnownError(line) || klipperErrorMarkers.contains(where: line.contains) { return .error }
            if klipperWarningMarkers.contains(where: line.contains) { return .warning }
            return .info
        case .moonraker:
            if moonrakerErrorMarkers.contains(where: line.contains) { return .error }
            if moonrakerWarningMarkers.contains(where: line.contains) { return .warning }
            return .info
        }
    }

    private static let klipperErrorMarkers = [
        "Transition to shutdown state", "shutdown:", "Lost communication", "Timer too close", "Traceback",
        "Exception", "Internal error", "!! ", "Error ", "error:",
    ]
    private static let klipperWarningMarkers = [
        "Unknown command", "Timeout with MCU", "Rescheduled timer", "retransmit", "Warning", "warning", "Dumping ",
    ]
    private static let moonrakerErrorMarkers = ["Traceback", "Error", "ERROR", "Exception"]
    private static let moonrakerWarningMarkers = ["Warning", "WARNING", "warning", "pending:", "Klippy Connection Removed", "Unauthorized"]
}
