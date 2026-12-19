// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Why no printer turned up (forge-ios#27): Klipper printers are found only when Moonraker
/// announces them, which its `[zeroconf]` section turns on. Thingforge can't see or change the
/// printer's configuration, so this explains and points to Moonraker's documentation; entering
/// the address always works.
struct PrinterNotFoundSectionView: View {
    static let moonrakerZeroconfDocs = URL(string: "https://moonraker.readthedocs.io/en/latest/configuration/#zeroconf")!

    var body: some View {
        Section {
            Label {
                Text("Klipper printers show up here only when Moonraker announces them, which needs a [zeroconf] section in moonraker.conf. Many Klipper installs leave it out. Whoever looks after the printer can add it; Moonraker's documentation explains how.")
            } icon: {
                Image(systemName: "wifi.exclamationmark").foregroundStyle(.secondary)
            }
            Link(destination: Self.moonrakerZeroconfDocs) {
                HStack {
                    Label("Moonraker's Zeroconf Documentation", systemImage: "book.pages")
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.forward").foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            NavigationLink(value: AddPrinterRoute.help(.zeroconf)) {
                Label("Why a Printer Doesn't Show Up", systemImage: "questionmark.circle")
            }
        } header: {
            Text("No Printers Found")
        } footer: {
            Text("You don't need it: enter the printer's address below, such as printer.local or its IP address.")
        }
    }
}
