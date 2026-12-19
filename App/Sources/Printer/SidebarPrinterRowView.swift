// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// A saved printer in the iPad sidebar: its badge in its own color and symbol (UI-36), its
/// name, and where its print stands when it's the one connected.
struct SidebarPrinterRowView: View {
    let record: PrinterRecord
    let store: PrinterStore
    let isSelected: Bool

    var body: some View {
        Label {
            Text(record.name)
            if isSelected, store.hasJob {
                Text(PrintAccessoryText.detail(progress: store.progress, timeLeft: nil, paused: store.isPaused))
                    .monospacedDigit()
            }
        } icon: {
            IdentityBadge(record.touch, size: .small)
        }
    }
}
