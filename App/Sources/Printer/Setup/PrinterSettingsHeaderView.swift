// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The top of a printer's settings, as Home's accessory settings open: the badge, the name and a
/// line saying where it stands. The state when the Printer tab is connected to it, else how
/// it's reached.
struct PrinterSettingsHeaderView: View {
    let touch: PersonalTouch
    let name: String
    let detail: String
    let status: PrinterDashboardStatus?

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            IdentityBadge(touch, size: .large)
            Text(name)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let status {
                PrinterStateBadge(status.state, label: status.stateLabel.map { Text($0) })
            }
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
