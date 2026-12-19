// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// The steps the add sheet pushes inside its own stack (UI-15, SWIFTUI-42).
enum AddPrinterRoute: Hashable {
    /// The connection step for a printer found on the network.
    case found(DiscoveredPrinter)
    /// The connection step for an address typed by hand.
    case address
    /// A help page.
    case help(HelpTopic)
}
