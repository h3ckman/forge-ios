// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The add sheet's pushed step: the printer's name and color, how to reach it, a test, and what's
/// on it, after the Gallery's Add Printer scene. Its check fills as soon as the form is valid
/// (UI-17, a task), and saves the printer.
struct PrinterConnectionStepView: View {
    @Binding var draft: PrinterDraft
    /// The id the new printer is saved under.
    let id: UUID
    let confirm: () -> Void

    var body: some View {
        Form {
            PrinterIdentitySectionView(draft: $draft)
            PrinterConnectionSectionView(draft: $draft)
            PrinterTestSectionView(draft: $draft, id: id)
            PrinterMachineSectionView(draft: $draft)
            PrinterHardwareSectionView(draft: $draft)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Connection")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(role: .confirm, action: confirm)
                    .disabled(!draft.isValid)
                    .accessibilityIdentifier("printer-setup.confirm")
            }
        }
    }
}
