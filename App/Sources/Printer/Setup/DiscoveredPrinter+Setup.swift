// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

extension DiscoveredPrinter {
    /// What it announced itself as, in the words the add sheet uses.
    var serviceTitle: String {
        switch service {
        case .moonraker: String(localized: "Klipper (Moonraker)")
        case .octoPrint: String(localized: "OctoPrint")
        case .prusaLink: String(localized: "PrusaLink")
        }
    }

    /// Whether one of `records` already reaches it: the same host and port, as people read them.
    func isSaved(in records: [PrinterRecord]) -> Bool {
        let here = PrinterConnectors.displayAddress(address).lowercased()
        return records.contains { PrinterConnectors.displayAddress($0.connection.address).lowercased() == here }
    }
}
