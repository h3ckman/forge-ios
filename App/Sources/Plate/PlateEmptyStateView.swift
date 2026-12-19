// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The empty plate's message over the canvas, on the one material panel, so the bed's lines
/// don't run through the words; "Opening Model…" while a file is read.
struct PlateEmptyStateView: View {
    let model: WorkspaceModel
    let importModel: () -> Void

    var body: some View {
        Group {
            if model.isImporting {
                ProgressView {
                    Text("Opening Model…", tableName: "Plate", comment: "Plate: while a model file is read")
                }
                .padding(Tokens.Spacing.l)
            } else {
                ContentUnavailableView {
                    Label {
                        Text("Nothing on the Plate", tableName: "Plate", comment: "Plate: empty, title")
                    } icon: {
                        Image(systemName: "cube.transparent")
                    }
                } description: {
                    Text("Add an STL, 3MF or OBJ from Files, or drop one here.", tableName: "Plate", comment: "Plate: empty, what to do")
                } actions: {
                    Button(action: importModel) {
                        Text("Import a Model…", tableName: "Plate", comment: "Plate: empty, opens Files")
                    }
                    .actionButton(.primary)
                    .accessibilityIdentifier("plate.empty.import")
                    Button { model.addTestCube() } label: {
                        Text("Add a Test Cube", tableName: "Plate", comment: "Plate: empty, adds a 20 mm cube")
                    }
                    .actionButton(.secondary)
                    .accessibilityIdentifier("plate.empty.test-cube")
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 360)
        .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        .padding(Tokens.Spacing.l)
    }
}
