// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// A folder's card art, as Journal tops an entry with a mosaic: up to four of its newest
/// covers in a 2×2 grid, the rest as quiet tiles; an empty folder is one tile with the folder
/// symbol. Hidden from VoiceOver: the card's words carry it.
///
/// App-side until ForgeUI has it (kit gap): the kit's `ArtCardLayout` mosaic is internal.
struct LibraryFolderArtView: View {
    let group: ProjectGroup
    let store: ProjectsStore

    /// The newest covers inside, at most four.
    static func covers(of group: ProjectGroup) -> [ProjectFile] {
        let files = group.allProjects.compactMap { LibraryItem.project($0).coverFile } + group.allLooseFiles
        return Array(files.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }.prefix(4))
    }

    var body: some View {
        let covers = Self.covers(of: group)
        Group {
            if covers.isEmpty {
                ConcentricRectangle()
                    .fill(.fill.tertiary)
                    .overlay {
                        Image(systemName: "folder.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.tint)
                    }
            } else {
                Grid(horizontalSpacing: Tokens.Spacing.xxs, verticalSpacing: Tokens.Spacing.xxs) {
                    GridRow {
                        tile(covers, 0)
                        tile(covers, 1)
                    }
                    GridRow {
                        tile(covers, 2)
                        tile(covers, 3)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func tile(_ covers: [ProjectFile], _ index: Int) -> some View {
        Group {
            if index < covers.count {
                LibraryThumbnail(file: covers[index], location: store.location(of: covers[index].url), side: 80)
            } else {
                Rectangle().fill(.fill.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(ConcentricRectangle())
    }
}
