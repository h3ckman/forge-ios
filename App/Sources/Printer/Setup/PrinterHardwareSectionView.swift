// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// What's on the printer now: the nozzle, the loaded material and the build plate, which the
/// preflight checks a file against before a remote start (forge D-17).
struct PrinterHardwareSectionView: View {
    @Binding var draft: PrinterDraft

    static let nozzleSizes: [Double] = [0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 0.8, 1.0]

    var body: some View {
        Section {
            Picker("Nozzle", selection: $draft.hardware.nozzleDiameter) {
                Text("Not Set").tag(Double?.none)
                ForEach(Self.nozzleSizes, id: \.self) { size in
                    Text("\(size.formatted()) mm").tag(Optional(size))
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("printer-setup.nozzle")
            PrinterFieldRowView(title: Text("Nozzle Material")) {
                TextField("Nozzle Material", text: $draft.hardware.nozzleMaterial.emptyAsNil, prompt: Text("Brass…"))
            }
            PrinterFieldRowView(title: Text("Loaded Material")) {
                TextField("Loaded Material", text: $draft.hardware.loadedMaterial.emptyAsNil, prompt: Text("PLA, PETG…"))
            }
            PrinterFieldRowView(title: Text("Build Plate")) {
                TextField("Build Plate", text: $draft.hardware.buildPlate.emptyAsNil, prompt: Text("Textured PEI…"))
            }
        } header: {
            Text("On the Printer Now")
        } footer: {
            Text("Before a remote start, the preflight checks the file against these.")
        }
    }
}
