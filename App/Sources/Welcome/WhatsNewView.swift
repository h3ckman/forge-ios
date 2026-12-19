// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What's New after an update, as Pages shows it: the version under the title, this release's
/// new things as full-color rows, and Continue. Update the rows with each release.
struct WhatsNewView: View {
    var version = WhatsNew.currentVersion
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WhatsNewSheet(
            title: Text("What's New"),
            subtitle: version.isEmpty ? nil : Text("Thingforge \(version)"),
            features: [
                .init(id: "printer", title: Text("The Printer Tab"),
                      detail: Text("What matters now comes first: the print, the temperatures, the camera and the printer's health."),
                      systemImage: "printer.fill", color: .blue),
                .init(id: "look", title: Text("Your Printer's Look"),
                      detail: Text("Give each printer a color and a symbol, so you know which one you're looking at."),
                      systemImage: "paintpalette.fill", color: .purple),
                .init(id: "appearance", title: Text("Appearance and Units"),
                      detail: Text("Light or Dark, °C or °F, millimeters or inches: choose them in Settings."),
                      systemImage: "circle.lefthalf.filled", color: .indigo),
            ],
            openTitle: Text("Open"),
            continueTitle: Text("Continue")
        ) {
            dismiss()
        }
        .accessibilityIdentifier("whats-new")
    }
}

#if DEBUG
#Preview("What's New · compact") { WhatsNewView(version: "1.2") }
#Preview("What's New · expanded") {
    WhatsNewView(version: "1.2")
        .environment(\.horizontalSizeClass, .regular)
        .environment(\.workspaceLayout, .expanded)
}
#Preview("What's New · AX5") { WhatsNewView(version: "1.2").dynamicTypeSize(.accessibility5) }
#endif
