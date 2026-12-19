// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Start From, on Create's home: New Plate and Import a Model as rows of one card, each the
/// zoom source of the plate it opens. Held, either offers Test Cube, as today's ＋ did.
struct CreateStartFromView: View {
    let newPlate: (AnyHashable?) -> Void
    let importModel: (AnyHashable?) -> Void
    let testCube: (AnyHashable?) -> Void
    @Environment(\.plateZoom) private var plateZoom

    static let newPlateSource = "create.new-plate"
    static let importSource = "create.import"

    var body: some View {
        RowsCard {
            row(Self.newPlateSource, systemImage: "square.dashed", action: newPlate) {
                Text("New Plate", tableName: "Create", comment: "Create's home: opens an empty plate")
            } line: {
                Text("An empty plate to add models to", tableName: "Create", comment: "Create's home: what New Plate opens")
            }
            row(Self.importSource, systemImage: "square.and.arrow.down", action: importModel) {
                Text("Import a Model", tableName: "Create", comment: "Create's home: opens a model from Files on a plate")
            } line: {
                Text("STL, 3MF or OBJ from Files", tableName: "Create", comment: "Create's home: what Import a Model opens")
            }
        }
    }

    private func row(_ source: String, systemImage: String, action: @escaping (AnyHashable?) -> Void,
                     @ViewBuilder title: () -> Text, @ViewBuilder line: () -> Text) -> some View {
        Button { action(source) } label: {
            LabeledContent {
                EmptyView()
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        title()
                        line().font(.footnote).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: systemImage).foregroundStyle(.tint)
                }
            }
        }
        .buttonStyle(.linkRow)
        .contextMenu {
            Button { testCube(source) } label: {
                Label { Text("Test Cube", tableName: "Create", comment: "Create's home: a plate with the test cube") } icon: {
                    Image(systemName: "cube")
                }
            }
        }
        .plateZoomSource(id: source, in: plateZoom)
        .accessibilityIdentifier(source)
    }
}

extension View {
    /// Marks the view as where the plate's cover zooms from, when the root gave a namespace.
    @ViewBuilder func plateZoomSource(id: String, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            zoomSource(id: id, in: namespace)
        } else {
            self
        }
    }
}
