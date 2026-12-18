// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import PrinterDoctor
import PrinterKit
@testable import Forge

/// Printer Health's rows and Search's printer history: a finding becomes a row with its
/// severity in words and a link to its lines; a job's end has a symbol beside its words; and
/// the history groups by day.
@Suite("Printer health page and history", .serialized) @MainActor
struct PrinterHealthPageTests {
    @Test("A finding's row has its title, severity words, next step and a link to its first lines")
    func findingRow() async throws {
        let store = await PrinterStore.doctorPreview()
        let diagnosis = try #require(store.doctor.diagnosis)
        let finding = try #require(diagnosis.findings.first { !$0.evidence.isEmpty && $0.severity == .problem })
        let row = PrinterFindingRow(finding)
        #expect(row.title == DoctorText.title(finding))
        #expect(row.detail == DoctorText.detail(finding))
        #expect(row.nextStep == DoctorText.nextStep(finding))
        #expect(row.severityWords == "Needs attention")
        #expect(row.evidence == finding.evidence.first)
        #expect(row.evidenceTitle == PrinterFindingRow.evidenceTitle(places: finding.evidence.count))
    }

    @Test("The link says how many places when there are several, and is absent with none")
    func evidenceTitles() {
        #expect(PrinterFindingRow.evidenceTitle(places: 0) == nil)
        #expect(PrinterFindingRow.evidenceTitle(places: 1) == "Show in the Log")
        #expect(PrinterFindingRow.evidenceTitle(places: 3) == "Show in the Log (3 places)")
    }

    @Test("A print that simply finished isn't listed as a finding; everything else is")
    func shownFindings() async throws {
        let store = await PrinterStore.doctorPreview()
        let diagnosis = try #require(store.doctor.diagnosis)
        let shown = PrinterFindingRow.shown(in: diagnosis).map(\.id)
        let expected = diagnosis.findings.filter { finding in
            if case .jobEnd(let end) = finding.kind { return end.cause != .completed }
            return true
        }.map(\.id)
        #expect(shown == expected)
        #expect(!shown.isEmpty)
    }

    @Test("A job's end has its own symbol: the stopped print a failure, a finished one a check")
    func jobEndSymbols() async throws {
        let store = await PrinterStore.doctorPreview()
        let jobs = try #require(store.doctor.diagnosis?.jobs)
        let stopped = try #require(jobs.first { $0.endedBadly })
        #expect(stopped.endSymbol == "exclamationmark.octagon.fill")
        if let finished = jobs.first(where: { $0.cause == .completed }) {
            #expect(finished.endSymbol == "checkmark.circle.fill")
        }
    }

    @Test("History groups jobs by day, latest first, undated last")
    func historyDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let monday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
        let tuesday = try #require(calendar.date(byAdding: .day, value: 1, to: monday))
        let jobs = [
            JobRecord(id: "1", file: "a.gcode", state: .complete, ended: monday),
            JobRecord(id: "2", file: "b.gcode", state: .cancelled, ended: tuesday),
            JobRecord(id: "3", file: "c.gcode", state: .error, started: monday.addingTimeInterval(3_600)),
            JobRecord(id: "4", file: "d.gcode", state: .complete),
        ]
        let days = PrinterHistoryDay.days(jobs, calendar: calendar)
        #expect(days.map { $0.jobs.map(\.id) } == [["2"], ["3", "1"], ["4"]])
        #expect(days[0].title(now: tuesday, calendar: calendar) == "Today")
        #expect(days[1].title(now: tuesday, calendar: calendar) == "Yesterday")
        #expect(days[2].title(now: tuesday, calendar: calendar) == "No Date")
    }

    @Test("A job's outcome says how it ended with a symbol beside the words")
    func outcomes() {
        let states: [JobState] = [.complete, .cancelled, .error, .printing, .paused, .idle]
        let outcomes = states.map(PrinterJobOutcome.init)
        #expect(outcomes.map(\.words) == ["Finished", "Cancelled", "Failed", "Printing", "Paused", "Ended"])
        #expect(Set(outcomes.map(\.symbol)).count == states.count)
    }
}
