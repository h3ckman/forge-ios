// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A preflight check as a row: its symbol in the state's color, its title and what it found.
/// A check the person must tick is a switch; a passed or failed one only reads, as Health's
/// Checklist shows each item's state with a symbol and words.
struct PreflightCheckRowView: View {
    let row: PreflightRow
    @Binding var isTicked: Bool

    var body: some View {
        if row.needsTick {
            Toggle(isOn: $isTicked) { label }
        } else {
            label
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(row.state))
        }
    }

    private var label: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(row.title)
                if let detail = row.detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: row.symbol)
                .foregroundStyle(color)
                .accessibilityLabel(Text(row.state))
        }
    }

    private var color: AnyShapeStyle {
        switch row.kind {
        case .passed: AnyShapeStyle(Tokens.Color.Status.success)
        case .failed: AnyShapeStyle(Tokens.Color.Status.critical)
        case .warning: AnyShapeStyle(Tokens.Color.Status.warning)
        case .confirm: AnyShapeStyle(.secondary)
        }
    }
}
