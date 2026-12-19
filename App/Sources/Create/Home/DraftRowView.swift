// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// The draft in progress, in Continue: its last photo or art, its description or "New Part",
/// and how many sizes and photos it has.
struct DraftRowView: View {
    let session: CaptureSession

    var body: some View {
        MediaRow(title, chips: chips) {
            picture
        }
    }

    private var title: Text {
        let description = session.description.trimmingCharacters(in: .whitespacesAndNewlines)
        return description.isEmpty
            ? Text("New Part", tableName: "Create", comment: "Create's home: a draft with no description yet")
            : Text(verbatim: description)
    }

    private var chips: [RowChip] {
        var chips: [RowChip] = []
        let sizes = session.record.dimensions.count
        if sizes > 0 {
            chips.append(RowChip(id: "sizes", title: Text("^[\(sizes) size](inflect: true)", tableName: "Create",
                                                         comment: "Create's home: how many sizes the draft has"),
                                 systemImage: "ruler"))
        }
        let photos = session.record.photos.count
        if photos > 0 {
            chips.append(RowChip(id: "photos", title: Text("^[\(photos) photo](inflect: true)", tableName: "Create",
                                                          comment: "Create's home: how many photos the draft has"),
                                 systemImage: "photo"))
        }
        return chips
    }

    @ViewBuilder private var picture: some View {
        if let last = session.photoURLs.last, let image = UIImage(contentsOfFile: last.path) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            GeneratedArt(.from(.modeling, seed: UInt64(max(0, session.record.created.timeIntervalSince1970)), color: .indigo))
        }
    }
}
