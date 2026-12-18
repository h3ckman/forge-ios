// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterDoctor

/// One of the printer doctor's findings as its row shows it: what it is, how bad in words as
/// well as a symbol (UI-42), what to do, and the log lines behind it.
struct PrinterFindingRow: Identifiable, Equatable {
    let id: String
    let severity: Severity
    let title: String
    let detail: String
    let nextStep: String?
    /// Where the log opens: the first of the finding's lines, when it has some.
    let evidence: LogRange?
    /// "Show in the Log", with how many places when there are several.
    let evidenceTitle: String?

    init(_ finding: Finding) {
        id = finding.id
        severity = finding.severity
        title = DoctorText.title(finding)
        detail = DoctorText.detail(finding)
        nextStep = DoctorText.nextStep(finding)
        evidence = finding.evidence.first
        evidenceTitle = Self.evidenceTitle(places: finding.evidence.count)
    }

    /// "Show in the Log", with how many places when there are several; nil for none.
    static func evidenceTitle(places: Int) -> String? {
        switch places {
        case 0: nil
        case 1: String(localized: "Show in the Log")
        default: String(localized: "Show in the Log (\(places) places)")
        }
    }

    /// How bad it is, in words.
    var severityWords: String { DoctorText.health(severity) }

    /// The findings a health page lists: every one but a print that simply finished, which
    /// Recent Jobs already shows.
    static func shown(in diagnosis: Diagnosis) -> [PrinterFindingRow] {
        diagnosis.findings.filter { finding in
            if case .jobEnd(let end) = finding.kind { return end.cause != .completed }
            return true
        }
        .map(PrinterFindingRow.init)
    }
}
