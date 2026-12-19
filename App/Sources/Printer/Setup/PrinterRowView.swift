// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// A saved printer in Settings › Printers: its badge in its own color and symbol (UI-36), its
/// name, how it's reached, and, for the printer the Printer tab is connected to, its state, as
/// Find My lists devices with a status beside each. At the largest sizes the state goes under the
/// name, as `StatusRow` puts it (UI-44).
struct PrinterRowView: View {
    let record: PrinterRecord
    /// The state, when the Printer tab is connected to this printer.
    let status: PrinterDashboardStatus?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacksBadge = typeSize >= .xxxLarge
        LabeledContent {
            if !stacksBadge { badge }
        } label: {
            Label {
                Text(record.name).lineLimit(2)
                Text(Self.detail(record)).font(.subheadline).foregroundStyle(.secondary)
                if stacksBadge { badge }
            } icon: {
                IdentityBadge(record.touch, size: .small)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var badge: some View {
        if let status {
            PrinterStateBadge(status.state, label: status.stateLabel.map { Text($0) })
                .fixedSize()
        }
    }

    /// "Klipper (Moonraker) · forge-pi.local", or the connector alone where there's no address.
    static func detail(_ record: PrinterRecord) -> String {
        let connector = PrinterConnectors.title(record.connection.connector)
        let address = PrinterConnectors.displayAddress(record.connection.address)
        return address.isEmpty ? connector : "\(connector) · \(address)"
    }
}
