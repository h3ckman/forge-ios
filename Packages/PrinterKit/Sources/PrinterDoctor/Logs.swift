// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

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
    /// Where line 1 starts in the file, in bytes, where it's known: what's left to read
    /// before it.
    public var startOffset: Int?

    public var id: String { name }

    public init(source: LogSource, name: String, lines: [String], isTail: Bool = false, startOffset: Int? = nil) {
        self.source = source
        self.name = name
        self.lines = lines
        self.isTail = isTail
        self.startOffset = startOffset ?? (isTail ? nil : 0)
    }

    /// Splits `text` into lines. A tail starts mid-line, so its first, partial line is dropped.
    /// `offset` is where `text` starts in the file, when known.
    public init(source: LogSource, name: String, text: String, isTail: Bool = false, offset: Int? = nil) {
        var lines = Self.split(text)
        var start = offset
        if isTail, !lines.isEmpty {
            lines.removeFirst()
            start = offset.map { $0 + Self.firstLineBytes(text) }
        }
        self.init(source: source, name: name, lines: lines, isTail: isTail, startOffset: start)
    }

    /// The lines of `earlier`, the bytes just before this document in the same file, put in
    /// front. Its first, partial line is dropped unless it starts the file. Returns how many
    /// lines came in front: every line number moves by that much.
    @discardableResult
    public mutating func prepend(_ earlier: LogText) -> Int {
        guard let start = startOffset, let from = earlier.offset, from < start else { return 0 }
        var added = Self.split(earlier.text)
        var newStart = from
        if from > 0 {
            guard !added.isEmpty else { return 0 }
            added.removeFirst()
            newStart = from + Self.firstLineBytes(earlier.text)
        }
        // Nothing whole came in: the line before is longer than what was read.
        guard newStart < start else { return 0 }
        lines.insert(contentsOf: added, at: 0)
        startOffset = newStart
        isTail = newStart > 0
        return added.count
    }

    private static func split(_ text: String) -> [String] {
        // "\r\n" is one Character in Swift, so it's a separator of its own.
        var lines = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" }).map(String.init)
        if lines.last == "" { lines.removeLast() }
        return lines
    }

    /// Bytes up to and including the first line break (all of `text` when there's none).
    private static func firstLineBytes(_ text: String) -> Int {
        let utf8 = text.utf8
        guard let newline = utf8.firstIndex(of: UInt8(ascii: "\n")) else { return utf8.count }
        return utf8.distance(from: utf8.startIndex, to: newline) + 1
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

/// Which lines of a log to show: the level and search the log viewer asks for, and lines
/// that show whatever they say (the evidence).
public struct LogFilter: Sendable, Hashable {
    public var minimum: LogLevel
    public var query: String
    public var keep: ClosedRange<Int>?

    public init(minimum: LogLevel = .info, query: String = "", keep: ClosedRange<Int>? = nil) {
        self.minimum = minimum
        self.query = query
        self.keep = keep
    }

    /// The 1-based numbers of the lines that pass, in order. Meant to run off the main
    /// actor: it reads every line once, stops with `CancellationError` when its task is
    /// cancelled, and reports the share read to `progress` now and then.
    public func lines(of document: LogDocument, levels: [LogLevel], progress: (@Sendable (Double) -> Void)? = nil) throws -> [Int] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let total = document.lines.count
        var result: [Int] = []
        for (index, text) in document.lines.enumerated() {
            if index & 4095 == 0, index > 0 {
                try Task.checkCancellation()
                progress?(Double(index) / Double(total))
            }
            let number = index + 1
            if keep?.contains(number) == true { result.append(number); continue }
            let level = index < levels.count ? levels[index] : .info
            guard level >= minimum else { continue }
            guard trimmed.isEmpty || text.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil else { continue }
            result.append(number)
        }
        try Task.checkCancellation()
        progress?(1)
        return result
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
