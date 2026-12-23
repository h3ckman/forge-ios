// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

/// The tour's tip on the Printer tab, once the welcome has closed and a printer is set up.
struct TourPrinterTip: Tip {
    @Parameter(.transient) static var printerConfigured: Bool = false

    var id: String { "tour.printer" }
    var title: Text { Text("Your printer at a glance") }
    var message: Text? { Text("What matters now comes first. Starting a print always goes through a quick check.") }
    var image: Image? { Image(systemName: "printer") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Welcome.$seen) { $0 }, #Rule(Self.$printerConfigured) { $0 }]
    }

    /// Follows the printers: one is set up.
    @MainActor static func update(printers: PrinterLibrary = .shared) {
        let configured = printers.selected != nil
        if printerConfigured != configured { printerConfigured = configured }
    }
}
