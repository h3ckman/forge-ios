// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import ProjectFormat
import ProjectStore
import SwiftUI

/// Get Info, as Files has it: the picture leading, the name with its extension, "kind · size",
/// one filled action (Print…, or View in 3D for a scan) and a second beside it; then the
/// Information rows, a project's G-code and scans, and Show in Files. In its own stack, with an
/// X that closes it (the inspector's column on iPad, a sheet at a detent on iPhone); the
/// columns' last column shows it without the X. Reads only (forge D-12).
struct LibraryInfoPageView: View {
    let item: LibraryItem
    let store: ProjectsStore
    let printers: PrinterLibrary
    /// A location's name as Files shows it, in place of its folder's.
    var name: String?
    /// Closes the inspector; nil where it's part of the page (the columns' last column).
    var close: (() -> Void)?
    @State private var opener = LibraryOpener()
    @State private var metadata: LibraryInfoFacts.Metadata?
    @State private var printing: ProjectFile?
    @State private var viewing: ProjectFile?
    @State private var printAfterViewing: ProjectFile?
    @Environment(LibraryDetails.self) private var details
    @Environment(AppRouter.self) private var router
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.timeZone) private var timeZone

    private var projectDetails: ProjectDetails? { item.project.flatMap { details.details[$0.url] } }

    var body: some View {
        NavigationStack {
            List {
                Section { header }
                Section {
                    ForEach(facts.facts) { fact in
                        LabeledContent {
                            Text(fact.value)
                        } label: {
                            Text(fact.label)
                        }
                        .redacted(reason: fact.isPending ? .placeholder : [])
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Information", tableName: "Library", comment: "Get Info: the section of facts")
                }
                if case .project(let project) = item { projectSections(project) }
                if let url = FilesApp.url(showing: item.folderURL) {
                    Section {
                        Button {
                            openURL(url)
                        } label: {
                            Label { Text("Show in Files", tableName: "Library", comment: "Get Info: opens the Files app at the item") } icon: {
                                Image(systemName: "arrow.up.forward.app")
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Text("Info", tableName: "Library", comment: "Get Info: the title, as Files has it"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let close {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close, action: close)
                    }
                }
            }
        }
        .task(id: item.id) {
            if let project = item.project { await details.load([project], location: store.location(of:)) }
            if case .file(let file, _) = item, file.kind == .gcode {
                metadata = .reading
                metadata = .read(await store.metadata(for: file))
            }
        }
        .sheet(item: $printing) { file in
            LibraryPrintSheetView(file: file, name: store.leavingName(of: file.url), location: store.location(of: file.url), printers: printers)
        }
        .fullScreenCover(item: $viewing, onDismiss: printAfterLooking) { file in
            ModelViewerCoverView(file: file, projects: store, print: { printAfterViewing = file })
        }
        .libraryOpening(opener)
        .accessibilityIdentifier("library.info")
    }

    private var facts: LibraryInfoFacts {
        let folder = store.folder(of: item.id)
        return LibraryInfoFacts(item: item, details: projectDetails, metadata: metadata,
                                place: LibraryInfoFacts.place(of: item.id, in: folder, folderPlace: folder?.place),
                                timeZone: timeZone)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            picture
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(name ?? item.displayName).font(.title3.bold()).lineLimit(3)
                Text(kindAndSize).font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            buttons
        }
        .padding(.vertical, Tokens.Spacing.xs)
    }

    @ViewBuilder private var picture: some View {
        Group {
            if case .folder(let group) = item {
                LibraryFolderArtView(group: group, store: store)
            } else {
                LibraryThumbnail(file: item.coverFile ?? scanPhoto, location: store.location(of: item.id), side: 240)
            }
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .frame(maxWidth: 240)
        .clipShape(.rect(cornerRadius: Tokens.Radius.m))
        .accessibilityHidden(true)
    }

    /// A scan with no model yet is pictured by its newest scan's first photo.
    private var scanPhoto: ProjectFile? {
        guard let photo = projectDetails?.captures.first(where: { $0.cover != nil })?.cover else { return nil }
        return ProjectFile(url: photo, kind: .model, folder: ProjectLayout.capturesFolder, size: nil, modified: nil)
    }

    private var kindAndSize: String {
        var parts = [LibraryInfoFacts.kind(of: item)]
        if case .folder = item {} else if let size = item.size, size > 0 { parts.append(size.formatted(.byteCount(style: .file))) }
        return parts.joined(separator: " · ")
    }

    // MARK: Actions

    /// Print… filled (the plate for a model, the print sheet for G-code; a project's as its
    /// page has it), else View in 3D; the other beside it.
    private var actions: (primary: LibraryItemAction?, secondary: LibraryItemAction?) {
        let top = LibraryItemActions(item: item, details: projectDetails).top
        let print = top.first { if case .printOnPlate = $0 { true } else if case .printSheet = $0 { true } else { false } }
        let look = top.first { if case .viewIn3D = $0 { true } else { false } }
        return print != nil ? (print, look) : (look, nil)
    }

    @ViewBuilder private var buttons: some View {
        let (primary, secondary) = actions
        if let primary {
            // Side by side only while each label fits on one line in half the width.
            ViewThatFits(in: .horizontal) {
                LibraryButtonPairLayout(spacing: Tokens.Spacing.s) { buttonPair(primary, secondary).lineLimit(1) }
                VStack(spacing: Tokens.Spacing.s) { buttonPair(primary, secondary) }
            }
            .disabled(opener.opening != nil)
        }
    }

    @ViewBuilder private func buttonPair(_ primary: LibraryItemAction, _ secondary: LibraryItemAction?) -> some View {
        actionButton(primary).actionButton(.primary, fillsWidth: true)
        if let secondary { actionButton(secondary).actionButton(.secondary, fillsWidth: true) }
    }

    @ViewBuilder private func actionButton(_ action: LibraryItemAction) -> some View {
        if case .printOnPlate(let models) = action, models.count > 1 {
            Menu {
                ForEach(models) { model in
                    Button(model.url.deletingPathExtension().lastPathComponent, systemImage: "cube") { perform(.printOnPlate([model])) }
                }
            } label: {
                label(action)
            }
            .accessibilityIdentifier(action.accessibilityID)
        } else {
            Button { perform(action) } label: { label(action) }
                .accessibilityIdentifier(action.accessibilityID)
        }
    }

    private func label(_ action: LibraryItemAction) -> some View {
        Label {
            if opener.opening != nil, case .printOnPlate = action {
                Text("Opening…", tableName: "Library", comment: "Get Info: Print… while the model is read")
            } else {
                Text(action.title)
            }
        } icon: {
            Image(systemName: action.systemImage)
        }
        .frame(maxWidth: .infinity)
    }

    private func perform(_ action: LibraryItemAction) {
        switch action {
        case .viewIn3D(let file):
            if file.opensOnPlate {
                viewing = file
            } else {
                opener.open(file, title: item.project?.name, store: store, workspace: openWorkspace, router: router)
            }
        case .printOnPlate(let models):
            if let model = models.first {
                opener.open(model, title: item.project?.name, store: store, workspace: openWorkspace, router: router)
            }
        case .printSheet(let file):
            printing = file
        default:
            break
        }
    }

    /// Print… from the 3D cover, once it has closed.
    private func printAfterLooking() {
        guard let file = printAfterViewing else { return }
        printAfterViewing = nil
        opener.open(file, title: item.project?.name, store: store, workspace: openWorkspace, router: router)
    }

    // MARK: A project's G-code and scans

    @ViewBuilder private func projectSections(_ project: Project) -> some View {
        let gcode = project.files.filter { $0.kind == .gcode }.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
        if !gcode.isEmpty {
            Section {
                ForEach(gcode) { file in
                    LibraryGCodeRowView(file: file, record: projectDetails?.prints[file.url], store: store) { printing = file }
                }
            } header: {
                Text("G-code", tableName: "Library", comment: "Get Info: a project's G-code files")
            }
        }
        if let scans = projectDetails?.captures, !scans.isEmpty {
            Section {
                ForEach(scans) { LibraryScanRowView(scan: $0) }
            } header: {
                Text("Scans", tableName: "Library", comment: "Get Info: a project's scans")
            }
        }
    }
}
