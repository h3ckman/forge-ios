// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a button is for, which sets its system style and size (forge
/// `design/components/buttons.md`). Every bordered button in the app goes through
/// `actionButton(_:)`, so sizes can't drift apart screen by screen.
public enum ActionButton: Sendable {
    /// The one thing a page, card or empty state is for: Slice, Open, Choose G-code.
    /// `.borderedProminent` at the regular size.
    case primary
    /// Another action beside a primary one, or a card's actions when none leads.
    /// `.bordered` at the regular size.
    case secondary
    /// A button inside a row or beside a line of text: Print Again, Sign In, a choice chip.
    /// `.bordered` at the small size.
    case inline

    var size: ControlSize {
        switch self {
        case .primary, .secondary: .regular
        case .inline: .small
        }
    }
}

public extension View {
    /// Gives the buttons, menus and links in this view the system style and size for `kind`.
    ///
    /// The size is set here rather than inherited, because containers change it:
    /// `ContentUnavailableView` draws its actions small, which made empty states differ from
    /// one another. Other actions that sit with a primary one in an empty state take no style at
    /// all: the system draws them as text.
    @ViewBuilder func actionButton(_ kind: ActionButton) -> some View {
        switch kind {
        case .primary: buttonStyle(.borderedProminent).controlSize(kind.size)
        case .secondary, .inline: buttonStyle(.bordered).controlSize(kind.size)
        }
    }
}

#Preview("Action buttons") {
    VStack(spacing: 24) {
        ContentUnavailableView {
            Label("No printer", systemImage: "printer")
        } description: {
            Text("Save G-code to print it from Files or an SD card.")
        } actions: {
            Button("Choose G-code…") {}.actionButton(.primary)
            Button("Set Up a Printer") {}
        }
        HStack {
            Button("Preview", systemImage: "eye") {}.actionButton(.secondary)
            Button("Print…", systemImage: "printer") {}.actionButton(.primary)
        }
        HStack {
            Text("3 h 12 m · 12 g")
            Spacer()
            Button("Print Again", systemImage: "arrow.clockwise") {}.actionButton(.inline)
        }
        .padding(.horizontal)
    }
}
