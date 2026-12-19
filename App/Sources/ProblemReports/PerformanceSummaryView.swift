// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI

/// iOS's latest daily summary of how Thingforge runs: how quickly it opens and resumes, its
/// pauses, its memory, how often iOS closed it, and the app's own timed work.
struct PerformanceSummaryView: View {
    let metrics: MetricSummary

    var body: some View {
        Form {
            Section {
                if let histogram = metrics.timeToFirstDraw, let median = histogram.percentile(0.5) {
                    LabeledContent("Typical Time to Open", value: ProblemReportText.duration(median))
                    if let slow = histogram.percentile(0.9) {
                        LabeledContent("Slowest Opens", value: ProblemReportText.duration(slow))
                    }
                }
                if let resume = metrics.resumeTime?.percentile(0.5) {
                    LabeledContent("Typical Time to Resume", value: ProblemReportText.duration(resume))
                }
                if let hangs = metrics.hangTime {
                    LabeledContent("Pauses", value: hangs.total.formatted())
                }
                if let peak = metrics.peakMemoryBytes {
                    LabeledContent("Most Memory Used", value: ProblemReportText.bytes(peak))
                }
                LabeledContent("Closed by iOS While Open", value: metrics.abnormalForegroundExits.formatted())
            } header: {
                Text(metrics.timeStampEnd ?? .now, format: .dateTime.weekday(.wide).day().month())
            }
            if !metrics.signposts.isEmpty {
                Section("Thingforge's Own Work") {
                    ForEach(metrics.signposts, id: \.name) { signpost in
                        LabeledContent {
                            if let median = signpost.durations?.percentile(0.5) {
                                Text("\(ProblemReportText.duration(median)) typical, \(signpost.count) times")
                            } else {
                                Text("\(signpost.count) times")
                            }
                        } label: {
                            Text(ProblemReportText.intervalName(signpost.name))
                        }
                    }
                }
            }
        }
        .navigationTitle("Performance")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("problem-reports.performance-page")
    }
}
