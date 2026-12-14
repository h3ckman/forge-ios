// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import GCodeKit
import ProjectFormat
import ProjectStore

/// Get Info for a Library item (Files' Get Info): its preview, Open, the facts (kind, size,
/// dates, where it is, whether it's on this device, what the slicer wrote), a project's prints
/// with Print Again and its captures, and Show in Files. Reads only (forge D-12).
struct LibraryInfoView: View {
    let item: LibraryItem
    let store: ProjectsStore
    let opener: LibraryOpener
    /// A location's name as Files shows it, in place of its folder's.
    var name: String?
    /// Closes the inspector or sheet; `nil` where it's part of the page (the columns' preview).
    var close: (() -> Void)?
    @State private var details = LibraryDetails.shared
    @State private var metadata: GCodeDocument.Metadata?
    @State private var printing: ProjectFile?
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL

    private var projectDetails: ProjectDetails? { item.project.flatMap { details.details[$0.url] } }

    var body: some View {
        List {
            Section {
                LibraryItemImage(item: item, store: store, side: 320, cornerRadius: Tokens.Radius.l)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(name ?? item.displayName).font(.title3.bold()).lineLimit(3)
                    Text(kind).font(.subheadline).foregroundStyle(.secondary)
                }
                if let file = openableFile {
                    Button {
                        opener.open(file, title: item.project?.name, store: store, workspace: openWorkspace)
                    } label: {
                        Label(opener.opening == file.url ? "Opening…" : "Open", systemImage: file.kind == .gcode ? "square.stack.3d.up" : "cube")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(opener.opening != nil)
                }
            }

            Section("Information") {
                ForEach(facts, id: \.label) { fact in
                    LabeledContent(fact.label, value: fact.value)
                }
            }

            if case .file(let file, _) = item, file.kind == .gcode {
                Section {
                    Button("Print Again", systemImage: "arrow.clockwise") { printing = file }
                }
            }

            if let project = item.project, case .project = item {
                let prints = project.files.filter { $0.kind == .gcode }.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
                if !prints.isEmpty {
                    Section("Prints") {
                        ForEach(prints) { file in
                            PrintRecordRow(file: file, record: projectDetails?.prints[file.url], store: store) { printing = file }
                        }
                    }
                }
                if let captures = projectDetails?.captures, !captures.isEmpty {
                    Section("Captures") { ForEach(captures) { CaptureRow(capture: $0) } }
                }
            }

            if let url = FilesApp.url(showing: item.folderURL) {
                Section {
                    Button("Show in Files", systemImage: "folder") { openURL(url) }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Info")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let close {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", action: close)
                }
            }
        }
        .task(id: item.id) {
            if let project = item.project { await details.load([project], location: store.location(of:)) }
            if case .file(let file, _) = item { metadata = await store.metadata(for: file) }
        }
        .sheet(item: $printing) { file in
            NavigationStack { PrintAgainView(file: file, location: store.location(of: file.url)) }
        }
    }

    private var openableFile: ProjectFile? {
        if case .file(let file, _) = item, file.opensIn3D { return file }
        return nil
    }

    private var kind: String {
        switch item {
        case .folder: String(localized: "Folder")
        case .project: String(localized: "Project")
        case .file(let file, _): file.kindName
        }
    }

    private struct Fact { let label: String; let value: String }

    private var facts: [Fact] {
        var facts: [Fact] = []
        switch item {
        case .folder(let group):
            let count = group.groups.count + group.projects.count + group.files.count
            facts.append(Fact(label: String(localized: "Contains"), value: count == 1 ? String(localized: "1 item") : String(localized: "\(count) items")))
        case .project(let project):
            facts.append(Fact(label: String(localized: "Models"), value: project.modelCount.formatted()))
            facts.append(Fact(label: String(localized: "Prints"), value: project.gcodeCount.formatted()))
        case .file(let file, _):
            if let size = file.size { facts.append(Fact(label: String(localized: "Size"), value: size.formatted(.byteCount(style: .file)))) }
        }
        if case .project = item, let size = item.size, size > 0 {
            facts.append(Fact(label: String(localized: "Size"), value: size.formatted(.byteCount(style: .file))))
        }
        if let modified = item.modified {
            facts.append(Fact(label: String(localized: "Modified"), value: modified.formatted(date: .abbreviated, time: .shortened)))
        }
        if let created = projectDetails?.created {
            facts.append(Fact(label: String(localized: "Created"), value: created.formatted(date: .abbreviated, time: .shortened)))
        }
        facts.append(Fact(label: String(localized: "Where"), value: place))
        if case .file(let file, _) = item {
            facts.append(Fact(label: String(localized: "On This Device"),
                              value: file.isInCloudOnly ? String(localized: "No, in iCloud") : String(localized: "Yes")))
            if let metadata { facts += gcodeFacts(metadata) }
        }
        return facts
    }

    private func gcodeFacts(_ metadata: GCodeDocument.Metadata) -> [Fact] {
        var facts: [Fact] = []
        if let duration = metadata.estimatedDuration {
            facts.append(Fact(label: String(localized: "Print Time"),
                              value: duration.formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2))))
        }
        if let grams = metadata.filamentGrams {
            facts.append(Fact(label: String(localized: "Filament"), value: grams.formatted(.number.precision(.fractionLength(grams < 10 ? 1 : 0))) + " g"))
        }
        if let layer = metadata.layerHeight {
            facts.append(Fact(label: String(localized: "Layer Height"), value: layer.formatted(.number.precision(.fractionLength(2))) + " mm"))
        }
        return facts
    }

    /// "iCloud Drive › 3d Printing › Minis": the location, then the folders down to the item.
    private var place: String {
        guard let folder = store.folder(of: item.id) else { return item.id.deletingLastPathComponent().lastPathComponent }
        let base = LibraryFolder.path(of: folder.url)
        let parent = LibraryFolder.path(of: item.id.deletingLastPathComponent())
        let inner = parent.count > base.count ? parent.dropFirst(base.count).split(separator: "/").map(String.init) : []
        return ([folder.place, folder.name] + inner).joined(separator: " › ")
    }
}

extension ProjectFile {
    /// "STL model", "G-code", "USDZ capture".
    var kindName: String {
        if kind == .gcode { return String(localized: "G-code") }
        let ext = url.pathExtension.uppercased()
        return isUSDZ ? String(localized: "\(ext) capture") : String(localized: "\(ext) model")
    }
}
