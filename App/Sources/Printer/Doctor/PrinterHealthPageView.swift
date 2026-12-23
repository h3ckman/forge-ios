// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor
import SwiftUI

/// Printer Health: what the printer doctor found (forge D-50), each finding with what it means,
/// what to do and the log lines that show it; the recent jobs and how each ended; and the logs
/// themselves. The summary leads with a symbol and words, as Settings' iCloud+ rows lead with a
/// status; the findings read like Health's Checklist. Check Again reads the printer once more.
struct PrinterHealthPageView: View {
    @Environment(PrinterStore.self) private var store
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        let doctor = store.doctor
        List {
            Section { summary(doctor) }

            if let diagnosis = doctor.diagnosis {
                Section("Findings") {
                    let findings = PrinterFindingRow.shown(in: diagnosis)
                    if findings.isEmpty {
                        Text("Nothing wrong in the printer's logs and recent jobs.").foregroundStyle(.secondary)
                    }
                    ForEach(findings) { PrinterFindingRowView(row: $0) }
                }

                if !diagnosis.jobs.isEmpty {
                    Section("Recent Jobs") {
                        ForEach(Array(diagnosis.jobs.enumerated()), id: \.offset) { _, job in
                            PrintJobRowView(job: job, evidence: job.jobID.flatMap { diagnosis.jobEvidence[$0]?.first })
                        }
                    }
                }
            }

            Section {
                ForEach(doctor.logs) { log in
                    NavigationLink(value: PrinterRoute.logFile(log.name)) {
                        LabeledContent(log.name, value: String(localized: "\(log.lines.count.formatted()) lines"))
                    }
                }
            } header: {
                Text("Logs")
            } footer: {
                Text("Thingforge reads these from the printer and checks them on this device. It never changes the printer.")
            }
        }
        .navigationTitle("Printer Health")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if doctor.phase == .checking {
                    ProgressView { Text("Checking…") }
                } else {
                    Button("Check Again", systemImage: "arrow.clockwise") { store.checkHealth() }
                        .disabled(store.link != .connected)
                        .accessibilityIdentifier("printer-health.check-again")
                }
            }
        }
    }

    /// How healthy the printer is, and when and from what it was checked; while the first check
    /// runs or after it failed, that instead.
    @ViewBuilder private func summary(_ doctor: PrinterDoctorStore) -> some View {
        if let diagnosis = doctor.diagnosis {
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
                Image(systemName: DoctorStyle.symbol(diagnosis.health))
                    .foregroundStyle(DoctorStyle.color(diagnosis.health))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(DoctorText.health(diagnosis.health)).font(.headline)
                    Text(Self.checked(diagnosis, timeZone: timeZone)).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("printer-health.summary")
        } else if case .failed(let why) = doctor.phase {
            Label {
                Text("Couldn't read the printer's logs: \(why)")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tokens.Color.Status.warning)
            }
        } else {
            Label {
                Text("Reading the printer's logs…")
            } icon: {
                ProgressView()
            }
        }
    }

    /// "Checked 10:42 from klippy.log and moonraker.log.", the time in `timeZone`.
    static func checked(_ diagnosis: Diagnosis, timeZone: TimeZone) -> String {
        let time = diagnosis.generatedAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
        let source = diagnosis.logs.isEmpty ? String(localized: "the job history") : diagnosis.logs.formatted(.list(type: .and))
        return String(localized: "Checked \(time) from \(source).")
    }
}
