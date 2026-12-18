// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor
import SwiftUI
import TipKit

/// The printer's health (forge D-50): OK, worth a look, or needs attention, from the checks over
/// its logs and recent jobs, as a card that opens the findings once there are some. The severity
/// shows as a symbol, a color and words (UI-42). Shown only when the connection can read them.
struct PrinterHealthCardView: View {
    let store: PrinterStore
    @Environment(\.openHelp) private var openHelp
    private let tip = PrinterHealthTip()

    var body: some View {
        let doctor = store.doctor
        if doctor.phase != .unavailable {
            VStack(spacing: Tokens.Spacing.s) {
                if doctor.diagnosis != nil {
                    TipView(tip) { _ in
                        tip.invalidate(reason: .actionPerformed)
                        openHelp(.printerDoctor)
                    }
                    NavigationLink(value: PrinterRoute.health) { content(doctor) }
                        .buttonStyle(.card)
                        .accessibilityHint(Text("Opens the findings and the printer's logs."))
                } else {
                    GroupBox { content(doctor) }
                        .groupBoxStyle(.card(padding: 0))
                }
            }
            .accessibilityIdentifier("printer.health")
            .onChange(of: doctor.diagnosis?.health, initial: true) { _, health in
                if let health, health > .ok, !PrinterHealthTip.needsLook { PrinterHealthTip.needsLook = true }
            }
        }
    }

    private func content(_ doctor: PrinterDoctorStore) -> some View {
        let health = doctor.diagnosis?.health
        return HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
            Image(systemName: DoctorStyle.symbol(health))
                .foregroundStyle(DoctorStyle.color(health))
                .font(.title3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text("Printer Health").font(.headline).foregroundStyle(.primary)
                if let diagnosis = doctor.diagnosis {
                    Text(DoctorText.health(diagnosis.health))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DoctorStyle.color(diagnosis.health))
                    Text(DoctorText.summary(diagnosis)).font(.callout).foregroundStyle(.secondary)
                } else if case .failed(let why) = doctor.phase {
                    Text("Couldn't read the printer's logs: \(why)").font(.callout).foregroundStyle(.secondary)
                } else {
                    Text("Reading the printer's logs…").font(.callout).foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if doctor.phase == .checking { ProgressView() }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
