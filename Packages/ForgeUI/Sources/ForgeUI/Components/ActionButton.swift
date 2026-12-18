// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a button is for, which sets its system style (forge `design/components/buttons.md`).
/// Every bordered button in the app goes through `actionButton(_:)`, so sizes can't drift
/// apart screen by screen.
public enum ActionButton: Sendable {
    /// The one thing a page, card or empty state is for: Slice, Open, Choose G-code.
    /// `.borderedProminent`, filled with the accent's fill (`prominentButton()`).
    case primary
    /// Any other bordered button: beside a primary one, a card's actions when none leads, or
    /// a button in a row (Print Again, Sign In). `.bordered`.
    case secondary

    /// One size for every bordered button at its own width: the size `ContentUnavailableView`
    /// gives its actions, so buttons in empty states and on pages match (Alex, 2026-12-13).
    static let size: ControlSize = .small
    /// A button that fills its column's width is large, as Apple's full-width buttons are
    /// (welcome sheets, a page's lead action); a thin bar across the screen reads as cramped
    /// (forge-ios#227).
    static let fullWidthSize: ControlSize = .large
}

public extension View {
    /// Gives the buttons, menus and links in this view the system style for `kind`, at the
    /// app's one button size; with `fillsWidth`, they stretch across their column at the
    /// full-width size.
    ///
    /// The size is set here rather than inherited, because containers change it:
    /// `ContentUnavailableView` draws its actions small and pages draw them regular, which
    /// made empty states and pages differ. Other actions that sit with a primary one in an
    /// empty state take no style at all: the system draws them as text.
    @ViewBuilder func actionButton(_ kind: ActionButton, fillsWidth: Bool = false) -> some View {
        let size = fillsWidth ? ActionButton.fullWidthSize : ActionButton.size
        let sizing: ButtonSizing = fillsWidth ? .flexible : .automatic
        // A stretched button draws a label as its title alone unless told otherwise; the icon
        // says what the action is (Slice's layers, Open's cube), so it stays.
        let styled = Group {
            if fillsWidth { labelStyle(.titleAndIcon) } else { self }
        }
        switch kind {
        case .primary: styled.prominentButton().controlSize(size).buttonSizing(sizing)
        case .secondary: styled.buttonStyle(.bordered).controlSize(size).buttonSizing(sizing)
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
        VStack {
            Button("Open on the Plate", systemImage: "cube") {}.actionButton(.primary, fillsWidth: true)
            Button("Add to Library", systemImage: "folder.badge.plus") {}.actionButton(.secondary, fillsWidth: true)
        }
        .padding(.horizontal)
        HStack {
            Text("3 h 12 m · 12 g")
            Spacer()
            Button("Print Again", systemImage: "arrow.clockwise") {}.actionButton(.secondary)
        }
        .padding(.horizontal)
    }
}
