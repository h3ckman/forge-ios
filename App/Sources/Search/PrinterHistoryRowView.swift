// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// A past job: the file, when it ended and how long it printed, with how it ended as the value.
struct PrinterHistoryRowView: View {
    let job: JobRecord
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let outcome = PrinterJobOutcome(job.state)
        // Side by side, with the outcome trailing as a value; stacked at the accessibility sizes (UI-44).
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout())
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text((job.file as NSString).lastPathComponent)
                if let detail = Self.detail(job) {
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Label {
                Text(outcome.words)
            } icon: {
                Image(systemName: outcome.symbol).foregroundStyle(outcome.color)
            }
            .foregroundStyle(.secondary)
        }
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        .accessibilityElement(children: .combine)
    }

    /// "10:42 · 3h 40m": when it ended and how long it printed.
    static func detail(_ job: JobRecord) -> String? {
        let when = (job.ended ?? job.started).map { $0.formatted(date: .omitted, time: .shortened) }
        let time = job.printingTime.map { Duration.seconds($0).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)) }
        let parts = [when, time].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
