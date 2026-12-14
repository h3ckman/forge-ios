// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import TipKit
import PrinterDoctor
import PrinterKit

/// The printer's health on the Printer tab (forge D-50): OK, worth a look, or needs
/// attention, from the checks over its logs and recent jobs. Shown only when the
/// connection can read them.
struct PrinterHealthCard: View {
    let store: PrinterStore
    @Environment(\.openHelp) private var openHelp
    private let tip = PrinterHealthTip()

    var body: some View {
        let doctor = store.doctor
        if doctor.phase != .unavailable {
            Card {
                HStack {
                    Image(systemName: DoctorStyle.symbol(doctor.diagnosis?.health)).foregroundStyle(DoctorStyle.color(doctor.diagnosis?.health))
                    Text("Printer health").font(.headline)
                    Spacer()
                    if doctor.phase == .checking { ProgressView().controlSize(.small) }
                }
                if let diagnosis = doctor.diagnosis {
                    TipView(tip) { _ in
                        tip.invalidate(reason: .actionPerformed)
                        openHelp(.printerDoctor)
                    }
                    Text(DoctorText.health(diagnosis.health)).font(.subheadline.weight(.semibold)).foregroundStyle(DoctorStyle.color(diagnosis.health))
                    Text(DoctorText.summary(diagnosis)).font(.callout).foregroundStyle(.secondary)
                } else if case .failed(let why) = doctor.phase {
                    Text("Couldn't read the printer's logs: \(why)").font(.callout).foregroundStyle(.secondary)
                } else {
                    Text("Reading the printer's logs…").font(.callout).foregroundStyle(.secondary)
                }
                ViewThatFits(in: .horizontal) {
                    HStack { links(doctor) }
                    VStack(alignment: .leading) { links(doctor) }
                }
            }
            .accessibilityElement(children: .contain)
            .onChange(of: doctor.diagnosis?.health, initial: true) { _, health in
                if let health, health > .ok, !PrinterHealthTip.needsLook { PrinterHealthTip.needsLook = true }
            }
        }
    }

    @ViewBuilder private func links(_ doctor: PrinterDoctorStore) -> some View {
        NavigationLink { PrinterHealthView(store: store) } label: { Label("Details", systemImage: "stethoscope") }
            .actionButton(.secondary)
            .disabled(doctor.diagnosis == nil)
        NavigationLink { LogViewer(doctor: doctor) } label: { Label("Logs", systemImage: "doc.text.magnifyingglass") }
            .actionButton(.secondary)
            .disabled(doctor.logs.isEmpty)
    }
}

/// What ended the last job, when it was cancelled or failed: the cause, the evidence and
/// the next step, on the Printer tab while no job is running.
struct JobSummaryCard: View {
    let store: PrinterStore

    /// The job to summarize: the last one, when it didn't simply finish and nothing is printing now.
    static func job(for store: PrinterStore) -> JobEnd? {
        guard !store.hasJob, let last = store.doctor.diagnosis?.lastJob else { return nil }
        switch last.cause {
        case .completed, .inProgress: return nil
        default: return last
        }
    }

    var body: some View {
        if let job = Self.job(for: store) {
            Card {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: job.endedBadly ? "exclamationmark.octagon.fill" : "xmark.circle")
                        .foregroundStyle(job.endedBadly ? Tokens.Color.Status.critical : Tokens.Color.Printer.idle)
                    Text(DoctorText.jobTitle(job)).font(.headline)
                }
                Text(DoctorText.story(job)).font(.callout)
                if let step = DoctorText.nextStep(job) {
                    Label { Text(step) } icon: { Image(systemName: "wrench.and.screwdriver") }
                        .font(.callout).foregroundStyle(.secondary)
                }
                if let id = job.jobID, let evidence = store.doctor.diagnosis?.jobEvidence[id]?.first {
                    NavigationLink { LogViewer(doctor: store.doctor, highlight: evidence) } label: {
                        Label("Show in the log", systemImage: "text.magnifyingglass")
                    }
                    .actionButton(.secondary)
                }
            }
        }
    }
}

enum DoctorStyle {
    static func color(_ severity: Severity?) -> AdaptiveColor {
        switch severity {
        case .ok: Tokens.Color.Status.success
        case .watch: Tokens.Color.Status.warning
        case .problem: Tokens.Color.Status.critical
        case nil: Tokens.Color.Printer.offline
        }
    }

    static func symbol(_ severity: Severity?) -> String {
        switch severity {
        case .ok: "checkmark.seal.fill"
        case .watch: "exclamationmark.triangle.fill"
        case .problem: "exclamationmark.octagon.fill"
        case nil: "stethoscope"
        }
    }
}

/// The printer doctor's first finding worth a look.
struct PrinterHealthTip: Tip {
    /// Set the first time the doctor finds something worth a look.
    @Parameter static var needsLook: Bool = false

    var id: String { "printer.health" }
    var title: Text { Text("Thingforge spotted something") }
    var message: Text? { Text("It read the printer's logs and found something worth a look. Details shows what and the lines behind it.") }
    var image: Image? { Image(systemName: "stethoscope") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.$needsLook) { $0 }]
    }
    var options: [any TipOption] { [MaxDisplayCount(1)] }
}
