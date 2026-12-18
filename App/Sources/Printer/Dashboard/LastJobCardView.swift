// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor
import SwiftUI

/// What ended the last job, when it was cancelled or failed and nothing prints now: the cause,
/// the story and the next step, as a card that opens the log at its lines when there are some.
struct LastJobCardView: View {
    let store: PrinterStore

    /// The job to tell about: the last one, when it didn't simply finish and nothing is printing now.
    static func job(for store: PrinterStore) -> JobEnd? {
        guard !store.hasJob, let last = store.doctor.diagnosis?.lastJob else { return nil }
        switch last.cause {
        case .completed, .inProgress: return nil
        default: return last
        }
    }

    var body: some View {
        if let job = Self.job(for: store) {
            Group {
                if let id = job.jobID, let evidence = store.doctor.diagnosis?.jobEvidence[id]?.first {
                    NavigationLink(value: PrinterRoute.log(highlight: evidence)) { content(job) }
                        .buttonStyle(.card)
                        .accessibilityHint(Text("Shows it in the log."))
                } else {
                    GroupBox { content(job) }
                        .groupBoxStyle(.card(padding: 0))
                }
            }
            .accessibilityIdentifier("printer.last-job")
        }
    }

    private func content(_ job: JobEnd) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
            Image(systemName: job.endedBadly ? "exclamationmark.octagon.fill" : "xmark.circle")
                .foregroundStyle(job.endedBadly ? Tokens.Color.Status.critical : Tokens.Color.Printer.idle)
                .font(.title3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(DoctorText.jobTitle(job)).font(.headline).foregroundStyle(.primary)
                Text(DoctorText.story(job)).font(.callout).foregroundStyle(.primary)
                if let step = DoctorText.nextStep(job) {
                    Label { Text(step) } icon: { Image(systemName: "wrench.and.screwdriver") }
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
