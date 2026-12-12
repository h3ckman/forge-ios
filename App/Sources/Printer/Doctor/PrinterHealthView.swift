// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import PrinterDoctor
import PrinterKit

/// The printer doctor's findings (forge D-50): each with what it means, what to do, and the
/// log lines that show it; the recent jobs and how each ended; the logs themselves.
struct PrinterHealthView: View {
    let store: PrinterStore

    var body: some View {
        let doctor = store.doctor
        List {
            if let diagnosis = doctor.diagnosis {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(DoctorText.health(diagnosis.health)).font(.headline)
                            Text("Checked \(diagnosis.generatedAt.formatted(date: .omitted, time: .shortened)) from \(diagnosis.logs.isEmpty ? String(localized: "the job history") : diagnosis.logs.formatted(.list(type: .and))).")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: DoctorStyle.symbol(diagnosis.health)).foregroundStyle(DoctorStyle.color(diagnosis.health))
                    }
                }

                let shown = diagnosis.findings.filter { finding in
                    if case .jobEnd(let end) = finding.kind { return end.cause != .completed }
                    return true
                }
                Section("Findings") {
                    if shown.isEmpty {
                        Text("Nothing wrong in the printer's logs and recent jobs.").foregroundStyle(.secondary)
                    }
                    ForEach(shown) { finding in
                        DoctorFindingRow(finding: finding, doctor: doctor)
                    }
                }

                if !diagnosis.jobs.isEmpty {
                    Section("Recent jobs") {
                        ForEach(Array(diagnosis.jobs.enumerated()), id: \.offset) { _, job in
                            DoctorJobRow(job: job, evidence: job.jobID.flatMap { diagnosis.jobEvidence[$0]?.first }, doctor: doctor)
                        }
                    }
                }
            }

            Section {
                ForEach(doctor.logs) { log in
                    NavigationLink { LogViewer(doctor: doctor, file: log.name) } label: {
                        LabeledContent(log.name, value: "\(log.lines.count.formatted()) lines")
                    }
                }
            } header: {
                Text("Logs")
            } footer: {
                Text("Thingforge reads these from the printer and checks them on this device. It never changes the printer.")
            }
        }
        .navigationTitle("Printer health")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if doctor.phase == .checking {
                    ProgressView()
                } else {
                    Button("Check again", systemImage: "arrow.clockwise") { store.checkHealth() }
                        .disabled(store.link != .connected)
                }
            }
        }
    }
}

private struct DoctorFindingRow: View {
    let finding: Finding
    let doctor: PrinterDoctorStore

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Label {
                Text(DoctorText.title(finding)).font(.headline)
            } icon: {
                Image(systemName: DoctorStyle.symbol(finding.severity)).foregroundStyle(DoctorStyle.color(finding.severity))
            }
            Text(DoctorText.detail(finding)).font(.callout)
            if let step = DoctorText.nextStep(finding) {
                Label { Text(step) } icon: { Image(systemName: "wrench.and.screwdriver") }
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let first = finding.evidence.first {
                NavigationLink { LogViewer(doctor: doctor, highlight: first) } label: {
                    Text(finding.evidence.count > 1 ? "Show in the log (\(finding.evidence.count) places)" : "Show in the log")
                }
                .font(.callout)
            }
        }
        .padding(.vertical, Tokens.Spacing.xxs)
    }
}

private struct DoctorJobRow: View {
    let job: JobEnd
    let evidence: LogRange?
    let doctor: PrinterDoctorStore

    var body: some View {
        let content = VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(job.file).lineLimit(1)
            HStack {
                Text(DoctorText.cause(job)).foregroundStyle(job.endedBadly ? Tokens.Color.Status.critical : Tokens.Color.Printer.idle)
                Spacer()
                if let ended = job.ended { Text(ended.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(.secondary) }
            }
            .font(.caption)
        }
        if let evidence {
            NavigationLink { LogViewer(doctor: doctor, highlight: evidence) } label: { content }
        } else {
            content
        }
    }
}
