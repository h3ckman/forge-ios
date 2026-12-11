// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import PrinterKit

/// SlicerKit's `GCodeGuard` as the Workspace's check before sending: inside the bed and the
/// build height, homed and heated before extruding, sane temperatures and extrusion,
/// heaters off at the end. The saved printer's build volume and nozzle tighten the limits;
/// without them the guard reads the bed and nozzle from the G-code's own header.
struct GuardChecker: GCodeChecking {
    func check(_ gcode: URL, printer: PrinterRecord?) async throws -> GCodeCheck {
        let report = try await GCodeGuard(configuration: Self.configuration(for: printer)).check(contentsOf: gcode)
        return GCodeCheck(findings: report.issues.map { issue in
            GCodeCheck.Finding(severity: Self.severity(issue.severity), rule: issue.rule.rawValue,
                               message: issue.message, line: issue.line)
        })
    }

    static func configuration(for printer: PrinterRecord?) -> GCodeGuard.Configuration {
        var configuration = GCodeGuard.Configuration()
        if let volume = printer?.machine.buildVolume {
            configuration.bedShape = [[0, 0], [volume.x, 0], [volume.x, volume.y], [0, volume.y]]
            configuration.maximumZ = volume.z
        }
        if let nozzle = printer?.hardware.nozzleDiameter {
            configuration.nozzleDiameter = nozzle
        }
        return configuration
    }

    static func severity(_ severity: GCodeGuard.Severity) -> GCodeCheck.Severity {
        switch severity {
        case .notice: .notice
        case .warning: .warning
        case .failure: .failure
        }
    }
}
