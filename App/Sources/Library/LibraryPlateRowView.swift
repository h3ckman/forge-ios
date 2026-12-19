// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A plate in progress in Plates in Progress: its picture, its title and "2 objects · Unsaved ·
/// 5 min ago", as the kit's `MediaRow`.
struct LibraryPlateRowView: View {
    let plate: KeptPlate
    let thumbnail: URL

    var body: some View {
        MediaRow(Text(plate.title), subtitle: subtitle) {
            picture
        }
        .accessibilityIdentifier("library.plate")
    }

    private var subtitle: Text {
        Text("^[\(plate.objectCount) object](inflect: true) · Unsaved · \(plate.kept, format: .relative(presentation: .named, unitsStyle: .abbreviated))",
             tableName: "Library", comment: "Plates in Progress: a plate's object count, then when it was kept")
    }

    private var picture: some View {
        ConcentricRectangle()
            .fill(.fill.tertiary)
            .overlay {
                if let image = UIImage(contentsOfFile: thumbnail.path) {
                    Image(uiImage: image).resizable().scaledToFit().padding(Tokens.Spacing.xxs)
                } else {
                    Image(systemName: "square.stack.3d.up").foregroundStyle(.secondary)
                }
            }
            .accessibilityHidden(true)
    }
}
