// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI

/// Settings › Help › Problem reports (forge D-60): what iOS reported about Thingforge
/// quitting, hanging or straining the device, kept on this device until the person sends or
/// deletes it. Reports of the same problem are one row.
struct ProblemReportsView: View {
    @State var model: ProblemReports
    @State private var confirmingDeleteAll = false

    init(model: ProblemReports = .shared) {
        _model = State(initialValue: model)
    }

    /// Reports of the same problem together, the newest group first.
    struct Group: Identifiable {
        var reports: [ProblemReport]
        var id: String { reports[0].signature.value + reports[0].diagnostic.kind.rawValue }
        var latest: ProblemReport { reports[0] }
    }

    static func groups(_ reports: [ProblemReport]) -> [Group] {
        var order: [String] = []
        var byKey: [String: [ProblemReport]] = [:]
        for r in reports.sorted(by: { $0.receivedAt > $1.receivedAt }) {
            let key = r.signature.value + r.diagnostic.kind.rawValue
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(r)
        }
        return order.map { Group(reports: byKey[$0]!) }
    }

    var body: some View {
        Form {
            if model.reports.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("No Problem Reports", systemImage: "checkmark.shield")
                    } description: {
                        Text("When Thingforge quits unexpectedly or stops responding, iOS gives it a report, usually the next time it opens. Reports stay on this device until you send or delete them.")
                    }
                }
            } else {
                Section {
                    ForEach(Self.groups(model.reports)) { group in
                        NavigationLink {
                            ProblemReportDetailView(model: model, reports: group.reports)
                        } label: {
                            ProblemReportRow(group: group)
                        }
                    }
                    .onDelete { offsets in
                        let groups = Self.groups(model.reports)
                        Task { for i in offsets { for r in groups[i].reports { await model.delete(r) } } }
                    }
                } footer: {
                    Text("Reports stay on this device for 30 days. Nothing is sent unless you send it.")
                }
            }
            Section {
                Toggle("Offer to Send After a Crash", isOn: $model.offersToSendAfterCrash)
            } footer: {
                Text("When Thingforge opens after quitting unexpectedly, it shows the report and asks whether to send it. You choose each time.")
            }
            if let latest = model.metrics.first {
                Section {
                    NavigationLink { PerformanceView(metrics: latest) } label: {
                        LabeledContent("Performance", value: (latest.timeStampEnd ?? .now).formatted(.dateTime.day().month()))
                    }
                } footer: {
                    Text("A daily summary from iOS of how quickly Thingforge opens and responds.")
                }
            }
        }
        .navigationTitle("Problem Reports")
        .toolbar {
            if !model.reports.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button("Delete All", systemImage: "trash", role: .destructive) { confirmingDeleteAll = true }
                }
            }
        }
        .confirmationDialog("Delete all problem reports?", isPresented: $confirmingDeleteAll, titleVisibility: .visible) {
            Button("Delete All", role: .destructive) { Task { await model.deleteAll() } }
        } message: {
            Text("They can't be sent once deleted.")
        }
        .task { if !model.loaded { await model.reload() } }
    }
}

struct ProblemReportRow: View {
    let group: ProblemReportsView.Group

    var body: some View {
        let r = group.latest
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(ProblemReportText.title(r.summary))
                    .fontWeight(group.reports.contains { !$0.seen } ? .semibold : .regular)
                HStack(spacing: 6) {
                    Text(r.occurredAt ?? r.receivedAt, format: .dateTime.day().month().hour().minute())
                    if let v = r.context?.appVersion ?? r.diagnostic.metadata.appVersion, !v.isEmpty { Text(verbatim: v) }
                    if group.reports.count > 1 { Text("\(group.reports.count) times") }
                    if r.sentAt != nil { Text("Sent") }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: ProblemReportText.symbol(r.diagnostic.kind))
                .foregroundStyle(r.diagnostic.kind == .crash ? .red : .orange)
        }
    }
}

/// The latest daily metrics: launch and resume times, hangs, memory, exits, and our intervals.
struct PerformanceView: View {
    let metrics: MetricSummary

    var body: some View {
        Form {
            Section {
                if let h = metrics.timeToFirstDraw, let median = h.percentile(0.5) {
                    LabeledContent("Typical time to open", value: ProblemReportText.duration(median))
                    if let slow = h.percentile(0.9) { LabeledContent("Slowest opens", value: ProblemReportText.duration(slow)) }
                }
                if let resume = metrics.resumeTime?.percentile(0.5) {
                    LabeledContent("Typical time to resume", value: ProblemReportText.duration(resume))
                }
                if let hangs = metrics.hangTime {
                    LabeledContent("Pauses", value: hangs.total.formatted())
                }
                if let peak = metrics.peakMemoryBytes {
                    LabeledContent("Most memory used", value: ProblemReportText.bytes(peak))
                }
                LabeledContent("Closed by iOS while open", value: metrics.abnormalForegroundExits.formatted())
            } header: {
                Text(metrics.timeStampEnd ?? .now, format: .dateTime.weekday(.wide).day().month())
            }
            if !metrics.signposts.isEmpty {
                Section("Thingforge's Own Work") {
                    ForEach(metrics.signposts, id: \.name) { s in
                        LabeledContent {
                            if let median = s.durations?.percentile(0.5) {
                                Text("\(ProblemReportText.duration(median)) typical, \(s.count) times")
                            } else {
                                Text("\(s.count) times")
                            }
                        } label: {
                            Text(ProblemReportText.intervalName(s.name))
                        }
                    }
                }
            }
        }
        .navigationTitle("Performance")
    }
}
