// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// A day of the printer's history, as Safari's History groups visits: the jobs that ended (or,
/// with no end, started) that day, latest first. Jobs with no date at all come last.
struct PrinterHistoryDay: Identifiable, Equatable {
    /// The day's start; nil for the jobs with no date.
    let day: Date?
    let jobs: [JobRecord]

    var id: Date { day ?? .distantPast }

    /// The jobs by day, the latest day first.
    static func days(_ jobs: [JobRecord], calendar: Calendar = .current) -> [PrinterHistoryDay] {
        let grouped = Dictionary(grouping: jobs) { job in Self.date(of: job).map(calendar.startOfDay) }
        return grouped
            .map { day, jobs in
                PrinterHistoryDay(day: day, jobs: jobs.sorted { (Self.date(of: $0) ?? .distantPast) > (Self.date(of: $1) ?? .distantPast) })
            }
            .sorted { ($0.day ?? .distantPast) > ($1.day ?? .distantPast) }
    }

    /// "Today", "Yesterday", "Monday 14 December", with the year when it isn't this one.
    func title(now: Date = .now, calendar: Calendar = .current) -> String {
        guard let day else { return String(localized: "No Date") }
        if calendar.isDate(day, inSameDayAs: now) { return String(localized: "Today") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(day, inSameDayAs: yesterday) {
            return String(localized: "Yesterday")
        }
        let format = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        return calendar.isDate(day, equalTo: now, toGranularity: .year)
            ? day.formatted(format)
            : day.formatted(format.year())
    }

    private static func date(of job: JobRecord) -> Date? { job.ended ?? job.started }
}
