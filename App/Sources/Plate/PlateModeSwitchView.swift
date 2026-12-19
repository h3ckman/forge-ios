// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Prepare · Preview in the plate's bottom bar, once there's G-code to preview: the bar's own
/// segmented control, words at every text size.
struct PlateModeSwitchView: View {
    @Binding var mode: WorkspaceModel.Mode

    var body: some View {
        Picker(selection: $mode) {
            Text("Prepare", tableName: "Plate", comment: "Plate: the mode that arranges the plate").tag(WorkspaceModel.Mode.prepare)
            Text("Preview", tableName: "Plate", comment: "Plate: the mode that shows the slice's G-code").tag(WorkspaceModel.Mode.preview)
        } label: {
            Text("Mode", tableName: "Plate", comment: "Plate: the mode switch's name")
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityIdentifier("plate.mode")
    }
}
