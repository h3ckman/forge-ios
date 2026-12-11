// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// Checks a slice's G-code before it goes to a printer: inside the bed, heated before
/// extruding, heaters off at the end (SlicerKit's `GCodeGuard`). Failures block Print;
/// warnings and notices are shown.
protocol GCodeChecking: Sendable {
    func check(_ gcode: URL, printer: PrinterRecord?) async throws -> GCodeCheck
}

/// What a check found.
struct GCodeCheck: Sendable, Equatable {
    enum Severity: Int, Sendable, Comparable {
        case notice, warning, failure
        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    struct Finding: Sendable, Equatable, Identifiable {
        var id: String { "\(rule)#\(line.map(String.init) ?? "-")#\(message)" }
        var severity: Severity
        /// The rule's stable name ("inside_bed").
        var rule: String
        var message: String
        /// 1-based line in the G-code, when the finding has one.
        var line: Int?
    }

    var findings: [Finding]

    /// Nothing that blocks sending.
    var isPassing: Bool { !findings.contains { $0.severity == .failure } }
}
