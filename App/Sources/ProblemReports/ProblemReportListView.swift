// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import ForgeUI
import SwiftUI

/// Settings › Help › Problem Reports (forge D-60): what iOS reported about Thingforge quitting,
/// hanging or straining the device, kept on this device until the person sends or deletes it.
/// Reports of the same problem are one row; then the offer after a crash, and iOS's daily
/// performance summary.
///
/// Rows push with view links, not value links: Settings' stack keeps its path as
/// `[SettingsRoute]`, which takes no other type. Value links need `SettingsRoute` cases for a
/// report and for Performance.
struct ProblemReportListView: View {
    @Bindable var model: ProblemReports
    @State private var confirmingDeleteAll = false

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
                    ForEach(ProblemReportsView.groups(model.reports)) { group in
                        NavigationLink {
                            ProblemReportView(model: model, reports: group.reports)
                        } label: {
                            ProblemReportRowView(group: group)
                        }
                    }
                    .onDelete { offsets in
                        let groups = ProblemReportsView.groups(model.reports)
                        Task { for i in offsets { for r in groups[i].reports { await model.delete(r) } } }
                    }
                } footer: {
                    Text("Reports stay on this device for 30 days. Nothing is sent unless you send it.")
                }
            }
            Section {
                Toggle("Offer to Send After a Crash", isOn: $model.offersToSendAfterCrash)
                    .accessibilityIdentifier("problem-reports.offer")
            } footer: {
                Text("When Thingforge opens after quitting unexpectedly, it shows the report and asks whether to send it. You choose each time.")
            }
            if let latest = model.metrics.first {
                Section {
                    NavigationLink {
                        PerformanceSummaryView(metrics: latest)
                    } label: {
                        IconTileRow(Text("Performance"), value: Text((latest.timeStampEnd ?? .now).formatted(.dateTime.day().month())),
                                    systemImage: "gauge.with.dots.needle.67percent", color: .green)
                    }
                    .accessibilityIdentifier("problem-reports.performance")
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
                        .accessibilityIdentifier("problem-reports.delete-all")
                        .confirmationDialog("Delete all problem reports?", isPresented: $confirmingDeleteAll,
                                            titleVisibility: .visible) {
                            Button("Delete All", role: .destructive) { Task { await model.deleteAll() } }
                        } message: {
                            Text("They can't be sent once deleted.")
                        }
                }
            }
        }
        .task { if !model.loaded { await model.reload() } }
        .accessibilityIdentifier("problem-reports")
    }
}

#if DEBUG
private struct ProblemReportListPreview: View {
    @State private var model = ProblemReports(store: ReportStore(directory: FileManager.default.temporaryDirectory
        .appendingPathComponent("problem-reports-preview-\(UUID().uuidString)")))
    var samples = true

    var body: some View {
        NavigationStack { ProblemReportListView(model: model) }
            .task { if samples { await ProblemReportSamples.add(to: model) } else { await model.reload() } }
    }
}

#Preview("Problem Reports · compact") { ProblemReportListPreview() }
#Preview("Problem Reports · expanded") { ProblemReportListPreview().environment(\.horizontalSizeClass, .regular) }
#Preview("Problem Reports · AX5") { ProblemReportListPreview().dynamicTypeSize(.accessibility5) }
#Preview("Problem Reports · empty") { ProblemReportListPreview(samples: false) }
#endif
