// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// A macro the printer defines: its name as G-code writes it, and its description.
struct PrinterMacroRowView: View {
    let macro: Macro

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(macro.name).monospaced()
            if let description = macro.description {
                Text(description).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
