// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The printer's name beside its badge, and its color as a menu with the name's own first: the
/// identity rows of the Gallery's Add Printer scene. The badge follows the name as it's typed.
struct PrinterIdentitySectionView: View {
    @Binding var draft: PrinterDraft

    var body: some View {
        Section {
            HStack(spacing: Tokens.Spacing.m) {
                IdentityBadge(draft.touch)
                TextField(text: $draft.name, prompt: Text(draft.host.isEmpty ? String(localized: "Printer Name") : draft.host)) {
                    Text("Name")
                }
                .submitLabel(.done)
                .accessibilityIdentifier("printer-setup.name")
            }
            Picker(selection: $draft.color) {
                Label("From the Name", systemImage: "textformat").tag(IdentityColor?.none)
                ForEach(IdentityColor.allCases) { color in
                    Text(color.name).tag(IdentityColor?.some(color))
                }
            } label: {
                Text("Color")
            } currentValueLabel: {
                Label {
                    draft.color == nil ? Text("From the Name") : Text(draft.touch.color.name)
                } icon: {
                    Image(uiImage: draft.touch.color.menuDot)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("printer-setup.color")
        } footer: {
            Text("Its color tells it apart in the tab bar, widgets and the Live Activity.")
        }
    }
}
