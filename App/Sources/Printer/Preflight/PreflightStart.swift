// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// One Start Print, from the tap to the printer's answer. Before Printing owns its own; the plate
/// keeps one outside the page, since its page can be rebuilt while the file uploads.
@MainActor
@Observable
final class PreflightStart {
    enum Phase: Equatable {
        case ready
        /// Uploading the file and starting the print.
        case starting
        /// What went wrong, in words; Start Print tries again.
        case failed(String)
        /// Printing, and the notification primer is due before the page closes.
        case startedWithPrimer
        /// Printing: the page is done.
        case started
    }

    private(set) var phase = Phase.ready

    var isStarting: Bool { phase == .starting }

    /// Uploads the file and starts it on the store's printer; `started` is called once it prints.
    func run(_ data: Data, filename: String, clearance: Clearance, on store: PrinterStore, started: (UploadResult) -> Void) async {
        guard !isStarting else { return }
        phase = .starting
        guard let result = await store.uploadAndPrint(data, filename: filename, clearance: clearance) else {
            phase = .failed(store.lastError ?? String(localized: "The print didn't start."))
            return
        }
        started(result)
        // The store leaves iOS's question to the primer.
        phase = await NotificationPrimer.isDue() ? .startedWithPrimer : .started
    }
}
