// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The print's phase as a tinted capsule, a symbol and its word, as the kit's
/// `PrinterStateBadge` draws a printer's state. Its symbol stays still: the kit badge's
/// continuous effects and haptics don't belong in a Live Activity, and the activity has a
/// cancelled phase the kit's states lack.
struct PrintPhaseBadgeView: View {
    let phase: PrintActivityState.Phase

    var body: some View {
        Label {
            Text(PrintActivityStyle.title(phase))
        } icon: {
            Image(systemName: PrintActivityStyle.symbol(phase))
        }
        .labelStyle(.capsule(.accent, size: .small))
        .tint(PrintActivityStyle.color(phase))
    }
}
