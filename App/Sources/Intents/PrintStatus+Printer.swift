// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import PrinterKit
import SwiftUI

/// The kit's print status card, filled from a printer's connection: the state as the Printer
/// tab's hero reads it (`PrinterDashboardStatus`), the printer's own look, the time left as the
/// big answer, and the heaters in the person's units on the heat scale.
extension PrintStatus {
    init(link: PrinterStore.Link, snapshot: PrinterSnapshot, lastError: String?, printerName: String,
         touch: PersonalTouch?, units: DisplayUnits, now: Date = .now) {
        let status = PrinterDashboardStatus(link: link, snapshot: snapshot, timeLeft: PrinterStore.timeLeft(in: snapshot),
                                            lastError: lastError, printerName: printerName, now: now)
        let percent = (status.progress ?? 0).formatted(.percent.precision(.fractionLength(0)))
        let headline: String = switch status.state {
        case .printing: status.timeLeft ?? String(localized: "\(percent) done")
        case .paused: String(localized: "Paused at \(percent)")
        default: status.stateWord
        }
        let nozzle = snapshot.heater(role: .nozzle(0))
        let bed = snapshot.heater(role: .bed)
        let reason: String? = switch status.state {
        case .error: snapshot.job?.state == .error ? snapshot.job?.message ?? status.message : status.message
        case .offline: status.message
        case .paused: snapshot.job?.message
        default: nil
        }
        self.init(printer: Text(printerName), color: touch?.color, symbol: touch?.symbol ?? "printer.fill",
                  state: status.state, job: Self.jobTitle(status: status, printerName: printerName, file: snapshot.job?.file), progress: status.progress,
                  headline: Text(headline), detail: (status.layer ?? status.finish).map { Text($0) },
                  nozzle: nozzle?.actual.map { Text(units.temperature($0)) },
                  bed: bed?.actual.map { Text(units.temperature($0)) },
                  nozzleHeat: Self.heat(actual: nozzle?.actual, target: nozzle?.target, scale: 270),
                  bedHeat: Self.heat(actual: bed?.actual, target: bed?.target, scale: 120),
                  message: reason.map { Text($0) })
    }

    @MainActor init(store: PrinterStore, touch: PersonalTouch?, units: DisplayUnits) {
        self.init(link: store.link, snapshot: store.snapshot, lastError: store.lastError, printerName: store.printerName,
                  touch: touch, units: units)
    }

    /// The file as Siri says it, without folders or the G-code extension, while the hero shows a
    /// job; nil when its title is the printer's own name.
    private static func jobTitle(status: PrinterDashboardStatus, printerName: String, file: String?) -> Text? {
        guard status.title != printerName, let file else { return nil }
        return Text(PrinterAnswers.display(file))
    }

    /// How near a heater is to its target, 0…1; against `scale` when it's off.
    private static func heat(actual: Double?, target: Double?, scale: Double) -> Double {
        guard let actual else { return 0 }
        let top = target.flatMap { $0 > 0 ? $0 : nil } ?? scale
        return min(max(actual / top, 0), 1)
    }
}
