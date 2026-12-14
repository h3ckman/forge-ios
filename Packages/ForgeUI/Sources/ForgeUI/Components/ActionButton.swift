// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a button is for, which sets its system style (forge `design/components/buttons.md`).
/// Every bordered button in the app goes through `actionButton(_:)`, so sizes can't drift
/// apart screen by screen.
public enum ActionButton: Sendable {
    /// The one thing a page, card or empty state is for: Slice, Open, Choose G-code.
    /// `.borderedProminent`.
    case primary
    /// Any other bordered button: beside a primary one, a card's actions when none leads, or
    /// a button in a row (Print Again, Sign In). `.bordered`.
    case secondary

    /// One size for every bordered button: the size `ContentUnavailableView` gives its
    /// actions, so buttons in empty states and on pages match (Alex, 2026-12-13).
    static let size: ControlSize = .small
}

public extension View {
    /// Gives the buttons, menus and links in this view the system style for `kind`, at the
    /// app's one button size.
    ///
    /// The size is set here rather than inherited, because containers change it:
    /// `ContentUnavailableView` draws its actions small and pages draw them regular, which
    /// made empty states and pages differ. Other actions that sit with a primary one in an
    /// empty state take no style at all: the system draws them as text.
    @ViewBuilder func actionButton(_ kind: ActionButton) -> some View {
        switch kind {
        case .primary: buttonStyle(.borderedProminent).controlSize(ActionButton.size)
        case .secondary: buttonStyle(.bordered).controlSize(ActionButton.size)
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
            Button("Print Again", systemImage: "arrow.clockwise") {}.actionButton(.secondary)
        }
        .padding(.horizontal)
    }
}
