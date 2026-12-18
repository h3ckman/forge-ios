// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// What the printer is, for slicing: its model and build volume in millimeters. Filled from what
/// it reports when it connects, for the person to check; every side empty clears the volume.
struct PrinterMachineSectionView: View {
    @Binding var draft: PrinterDraft

    var body: some View {
        Section {
            PrinterFieldRowView(title: Text("Model")) {
                TextField("Model", text: $draft.machine.model.emptyAsNil, prompt: Text("Ender-3, MK4…"))
                    .accessibilityIdentifier("printer-setup.model")
            }
            side(Text("Width (X)"), \.x, id: "width")
            side(Text("Depth (Y)"), \.y, id: "depth")
            side(Text("Height (Z)"), \.z, id: "height")
        } header: {
            Text("Machine")
        } footer: {
            Text("Build volume in millimeters. Filled in from what the printer reports when it connects; check it.")
        }
    }

    private func side(_ title: Text, _ axis: WritableKeyPath<BuildVolume, Double>, id: String) -> some View {
        PrinterFieldRowView(title: title) {
            TextField(value: Binding { draft.buildVolume(axis) } set: { draft.setBuildVolume(axis, $0) },
                      format: .number, prompt: Text("Not Set")) { title }
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("printer-setup.\(id)")
            if draft.buildVolume(axis) != nil {
                Text("mm").foregroundStyle(.secondary).accessibilityHidden(true)
            }
        }
    }
}
