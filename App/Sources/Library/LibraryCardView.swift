// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// An item in the grid: the kit's `ModelCard` with the file's thumbnail (a folder's mosaic),
/// its name, one line in words, and marks for what it is (Project, G-code, Scan) and In iCloud.
/// A spinner sits over the art while the item opens. The card style and its states come from
/// outside (`.buttonStyle(.card)`, `.selectionMark`).
struct LibraryCardView: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?
    /// A location's name at the root, in place of its folder's.
    var name: String?
    /// A location's place at the root ("On My iPhone · saving here"), in place of the line.
    var detail: String?
    var isOpening = false

    var body: some View {
        ModelCard(title: Text(name ?? item.name), source: Text(detail ?? item.line(details)), marks: marks) {
            art
                .overlay {
                    if isOpening {
                        ProgressView()
                            .controlSize(.large)
                            .padding()
                            .background(.thinMaterial, in: .circle)
                    }
                }
        }
        .accessibilityIdentifier("library.card")
    }

    @ViewBuilder private var art: some View {
        if case .folder(let group) = item {
            LibraryFolderArtView(group: group, store: store)
        } else {
            LibraryThumbnail(file: item.coverFile ?? scanPhoto, location: store.location(of: item.id), side: 240)
        }
    }

    /// A scan with no model yet is pictured by its newest scan's first photo.
    private var scanPhoto: ProjectFile? {
        guard let photo = details?.captures.first(where: { $0.cover != nil })?.cover else { return nil }
        return ProjectFile(url: photo, kind: .model, folder: ProjectLayout.capturesFolder, size: nil, modified: nil)
    }

    private var marks: [CardMark] {
        var marks: [CardMark] = []
        if item.isCapture(details) {
            marks.append(CardMark(id: "scan", title: Text("Scan"), systemImage: "camera.viewfinder"))
        } else if case .project = item {
            marks.append(CardMark(id: "project", title: Text("Project"), systemImage: "folder"))
        } else if case .file(let file, _) = item, file.kind == .gcode {
            marks.append(CardMark(id: "gcode", title: Text("G-code"), systemImage: "doc.text"))
        }
        if item.files.contains(where: \.isInCloudOnly) {
            marks.append(CardMark(id: "icloud", title: Text("In iCloud"), systemImage: "icloud"))
        }
        return marks
    }
}
