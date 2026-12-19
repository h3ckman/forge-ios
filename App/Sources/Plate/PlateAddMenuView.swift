// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Add, a floating glass ＋ at the canvas's bottom leading corner: From Library… (Files opened at
/// Library's save location), Import a Model… and Test Cube. Dropping a file on the plate still imports.
struct PlateAddMenuView: View {
    let model: WorkspaceModel
    /// Opens the Files picker; `fromLibrary` starts it in Library's folder.
    let importModel: (_ fromLibrary: Bool) -> Void

    var body: some View {
        Menu {
            Button { importModel(true) } label: {
                Label { Text("From Library…", tableName: "Plate", comment: "Plate: Add menu, Files at Library's folder") }
                    icon: { Image(systemName: "books.vertical") }
            }
            Button { importModel(false) } label: {
                Label { Text("Import a Model…", tableName: "Plate", comment: "Plate: Add menu, an STL, 3MF or OBJ from Files") }
                    icon: { Image(systemName: "square.and.arrow.down") }
            }
            Button { model.addTestCube() } label: {
                Label { Text("Test Cube", tableName: "Plate", comment: "Plate: Add menu, a 20 mm calibration cube") }
                    icon: { Image(systemName: "cube") }
            }
        } label: {
            Label { Text("Add", tableName: "Plate", comment: "Plate: the Add menu") } icon: { Image(systemName: "plus") }
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("plate.add")
    }
}
