// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// The top of a project's page, as three rows of its first section: the cover at 4:3 with View
/// in 3D on glass over its bottom trailing corner (decision 3; glass only on that control,
/// UI-33); the name, the file line and, with several locations, where it is; then the page's
/// one filled button (UI-23). Print… is the plate for one model, a menu of them for several, the
/// print sheet for the newest G-code when there's no model; a saved draft has Continue, bordered
/// when there's G-code to print.
struct LibraryProjectHeroView: View {
    let item: LibraryItem
    let store: ProjectsStore
    let details: ProjectDetails?
    /// Opens a saved draft in Create.
    let draftOpener: LibraryDraftOpener
    /// The file opening (downloading or reading), for Print…'s spinner.
    let opening: URL?
    let zoom: Namespace.ID
    let perform: (LibraryItemAction) -> Void

    var body: some View {
        picture
        words
        if let print { printButton(print) }
        if let project = item.project, LibraryDraftOpener.offersContinue(project, details: details) {
            LibraryContinueDraftButtonView(project: project.url, store: store, opener: draftOpener, isMain: print == nil)
                .listRowInsets(Self.buttonInsets)
        }
    }

    // MARK: Picture

    private var picture: some View {
        LibraryThumbnail(file: item.coverFile ?? scanPhoto, location: store.location(of: item.id), side: 600)
            .aspectRatio(4 / 3, contentMode: .fit)
            .frame(maxHeight: 420)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottomTrailing) {
                if let cover = item.coverFile, cover.opensIn3D {
                    Button {
                        perform(.viewIn3D(cover))
                    } label: {
                        Label { Text("View in 3D", tableName: "Library", comment: "Project page: looks at the cover model") } icon: { Image(systemName: "rotate.3d") }
                    }
                    .buttonStyle(.glass)
                    .zoomSource(id: cover.url, in: zoom)
                    .padding(Tokens.Spacing.m)
                    .accessibilityIdentifier("library.project.view-3d")
                }
            }
            .listRowInsets(EdgeInsets())
    }

    /// A scan with no model yet is pictured by its newest scan's first photo.
    private var scanPhoto: ProjectFile? {
        guard let photo = details?.captures.first(where: { $0.cover != nil })?.cover else { return nil }
        return ProjectFile(url: photo, kind: .model, folder: ProjectLayout.capturesFolder, size: nil, modified: nil)
    }

    // MARK: Words

    private var words: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Text(item.name).font(.title2.bold())
            if let fileLine { Text(fileLine).font(.subheadline).foregroundStyle(.secondary) }
            if store.folders.count > 1, let folder = store.folder(of: item.id) {
                Label {
                    Text("In \(folder.name) · \(folder.place)", tableName: "Library", comment: "Project page: the location it's in, then where that is")
                } icon: {
                    Image(systemName: "folder")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// "Twisted Vase.stl · 586 KB", or how many models when there are several.
    private var fileLine: String? {
        let models = item.files.filter { $0.kind == .model }
        if models.count > 1 {
            return String(localized: "\(models.count) models", table: "Library", comment: "Project page: how many models the project has")
        }
        guard let file = models.first ?? (item.files.count == 1 ? item.files.first : nil) else { return nil }
        return [file.name, file.size.map { $0.formatted(.byteCount(style: .file)) }].compactMap(\.self).joined(separator: " · ")
    }

    // MARK: Print…

    /// The models the plate opens, scans' models included; else the newest G-code.
    private var print: LibraryItemAction? {
        let models = item.files.filter(\.opensOnPlate)
        if !models.isEmpty { return .printOnPlate(models) }
        let newest = item.files.filter { $0.kind == .gcode }.max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
        return newest.map { .printSheet($0) }
    }

    @ViewBuilder private func printButton(_ action: LibraryItemAction) -> some View {
        Group {
            if case .printOnPlate(let models) = action, models.count > 1 {
                Menu {
                    ForEach(models) { model in
                        Button(model.url.deletingPathExtension().lastPathComponent, systemImage: "cube") { perform(.printOnPlate([model])) }
                    }
                } label: {
                    printLabel(models)
                }
            } else {
                Button { perform(action) } label: { printLabel(action.files) }
            }
        }
        .actionButton(.primary, fillsWidth: true)
        .disabled(opening != nil)
        .listRowInsets(Self.buttonInsets)
        .accessibilityIdentifier("library.project.print")
    }

    private static let buttonInsets = EdgeInsets(top: Tokens.Spacing.s, leading: Tokens.Spacing.l, bottom: Tokens.Spacing.s, trailing: Tokens.Spacing.l)

    private func printLabel(_ files: [ProjectFile]) -> some View {
        Group {
            if let opening {
                Label {
                    files.first { $0.url == opening }?.isInCloudOnly == true
                        ? Text("Downloading from iCloud…", tableName: "Library", comment: "Project page: Print… while the file downloads")
                        : Text("Opening…", tableName: "Library", comment: "Project page: Print… while the file is read")
                } icon: {
                    ProgressView()
                }
            } else {
                Label { Text("Print…", tableName: "Library", comment: "Project page: puts the model on the plate, or opens the print sheet") } icon: { Image(systemName: "printer") }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private extension LibraryItemAction {
    var files: [ProjectFile] {
        switch self {
        case .printOnPlate(let files), .share(let files): files
        case .printSheet(let file), .viewIn3D(let file), .modelPage(let file): [file]
        default: []
        }
    }
}
