// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// A model's files, when it has several or an archive: a row each with its render, name and
/// details; a row opens a menu to look at that file in 3D or print it.
struct ModelFilesCardView: View {
    let item: CatalogItem
    let loadsImages: Bool
    /// The file Print… is downloading, for its spinner.
    let working: URL?
    let isWorking: Bool
    let zoom: Namespace.ID
    let view: (CatalogFile) -> Void
    let print: (CatalogFile) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("Files", tableName: "Discover", comment: "Model page: header")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            RowsCard {
                ForEach(item.files) { file in
                    Menu {
                        Button {
                            view(file)
                        } label: {
                            Label(String(localized: "View in 3D", table: "Discover", comment: "Model page: opens the 3D viewer"),
                                  systemImage: "rotate.3d")
                        }
                        Button {
                            print(file)
                        } label: {
                            Label(String(localized: "Print…", table: "Discover", comment: "Model page: puts the model on the plate"),
                                  systemImage: "printer")
                        }
                    } label: {
                        row(file)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .disabled(isWorking)
                    .zoomSource(id: file.url, in: zoom)
                    .accessibilityIdentifier("model.file")
                }
            }
            if item.files.contains(where: \.isArchive) {
                Text("Zip archives are unpacked: Print… puts their models on the plate, and Download keeps their models and guides.",
                     tableName: "Discover", comment: "Model page: under the files")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("model.files")
    }

    private func row(_ file: CatalogFile) -> some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(file.name)
                    .lineLimit(2)
                    .truncationMode(.middle)
                if let detail = detail(file) {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } icon: {
            icon(file)
        }
        .font(.subheadline)
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget, alignment: .leading)
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.xs)
        .contentShape(.rect)
    }

    @ViewBuilder private func icon(_ file: CatalogFile) -> some View {
        Group {
            if working == file.url {
                ProgressView()
            } else if let thumbnail = file.thumbnail, loadsImages {
                AsyncImage(url: thumbnail) { $0.resizable().scaledToFit() } placeholder: { symbol(file) }
                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            } else {
                symbol(file)
            }
        }
        .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
        .accessibilityHidden(true)
    }

    private func symbol(_ file: CatalogFile) -> some View {
        Image(systemName: file.isArchive ? "doc.zipper" : "cube")
            .font(.title3)
            .foregroundStyle(.secondary)
    }

    /// "STL · 2.4 MB · 120 × 80 × 40 mm · 1.2K downloads · updated 3 Mar", as today.
    private func detail(_ file: CatalogFile) -> String? {
        let updated = file.modified.flatMap { modified in
            item.published.map { modified > $0.addingTimeInterval(86_400) } == true
                ? String(localized: "updated \(modified.formatted(date: .abbreviated, time: .omitted))", table: "Discover",
                         comment: "Model page: a file's detail, when it changed after the model was published")
                : nil
        }
        let downloads = file.downloads.map {
            String(localized: "\($0.formatted(.number.notation(.compactName))) downloads", table: "Discover",
                   comment: "Model page: a file's detail")
        }
        let parts = [file.format.uppercased(), file.bytes.map { Int64($0).formatted(.byteCount(style: .file)) },
                     file.dimensions?.formatted, downloads, updated].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
