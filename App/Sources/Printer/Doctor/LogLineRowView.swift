// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor
import SwiftUI

/// One line of a printer's log: its number, a symbol for a warning or an error (in its color),
/// and the text. A line that's evidence for a finding is marked with a flag as well as a tint.
struct LogLineRowView: View {
    let row: LogBrowser.Row
    @ScaledMetric(relativeTo: .caption2) private var numberWidth = 40

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the accessibility sizes the text takes the row's width, under its number (UI-44).
        let stacks = typeSize.isAccessibilitySize
        let layout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                Text(row.id, format: .number.grouping(.never))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
                    .frame(minWidth: stacks ? nil : numberWidth, alignment: .trailing)
                Image(systemName: symbol ?? "circle")
                    .font(.caption2)
                    .foregroundStyle(color)
                    .opacity(symbol == nil ? 0 : 1)
                if stacks { flag }
            }
            Text(row.text)
                .font(.caption.monospaced())
                .foregroundStyle(row.level == .stats ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                .lineLimit(row.level == .stats ? 3 : 8)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !stacks { flag }
        }
        // One separator inset for every row, whatever the width of its number.
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        .listRowBackground(row.marked ? Color(Tokens.Color.Status.warning).opacity(0.18) : nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityValue(Text(row.text))
    }

    /// A flag on a line that's evidence for a finding.
    @ViewBuilder private var flag: some View {
        if row.marked {
            Image(systemName: "flag.fill")
                .font(.caption2)
                .foregroundStyle(Tokens.Color.Status.warning)
        }
    }

    private var symbol: String? {
        switch row.level {
        case .error: "xmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .info, .stats: nil
        }
    }

    private var color: AnyShapeStyle {
        switch row.level {
        case .error: AnyShapeStyle(Tokens.Color.Status.critical)
        case .warning: AnyShapeStyle(Tokens.Color.Status.warning)
        case .info, .stats: AnyShapeStyle(.secondary)
        }
    }

    /// "Line 1204, error, evidence".
    private var accessibilityText: String {
        var parts = [String(localized: "Line \(row.id)")]
        switch row.level {
        case .error: parts.append(String(localized: "Error"))
        case .warning: parts.append(String(localized: "Warning"))
        case .info, .stats: break
        }
        if row.marked { parts.append(String(localized: "Evidence")) }
        return parts.joined(separator: ", ")
    }
}
