// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import GCodeKit
import ProjectFormat
import ProjectStore
import ModelViewer

/// A project page (round 3, 2.4 and 7.2; forge-ios#211): the model big, **Slice**, its prints
/// in words with **Print Again**, its captures, then its files, each opening in its 3D view,
/// and *Show in Files*. Get Info from ⓘ.
struct ProjectDetailView: View {
    let item: LibraryItem
    let store: ProjectsStore
    @Environment(LibraryDetails.self) private var details
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL
    /// The accent in use; swipe actions take no tint of their own.
    @Environment(\.tintColor) private var tintColor
    @State private var opener = LibraryOpener()
    @State private var printing: ProjectFile?
    @State private var info: LibraryItem?

    init(item: LibraryItem, store: ProjectsStore) {
        self.item = item
        self.store = store
    }

    init(project: Project, store: ProjectsStore) {
        self.init(item: .project(project), store: store)
    }

    private var projectDetails: ProjectDetails? { item.project.flatMap { details.details[$0.url] } }

    /// Models the plate can open, captures' models first.
    private var sliceable: [ProjectFile] {
        item.files.filter(\.opensOnPlate)
    }

    /// G-code, newest first.
    private var prints: [ProjectFile] {
        item.files.filter { $0.kind == .gcode }.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    var body: some View {
        List {
            Section {
                LibraryThumbnail(file: item.coverFile, location: store.location(of: item.id), side: 600)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .frame(maxHeight: 420)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text(item.name).font(.title2.bold())
                    if let line = fileLine { Text(line).font(.subheadline).foregroundStyle(.secondary) }
                    if store.folders.count > 1, let folder = store.folder(of: item.id) {
                        Label("In \(folder.name) · \(folder.place)", systemImage: "folder")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if !sliceable.isEmpty { sliceButton }
            }

            if !prints.isEmpty {
                Section("Prints") {
                    ForEach(prints) { file in
                        PrintRecordRow(file: file, record: projectDetails?.prints[file.url], store: store) { printing = file }
                    }
                }
            }

            if let captures = projectDetails?.captures, !captures.isEmpty {
                Section("Captures") {
                    ForEach(captures) { CaptureRow(capture: $0) }
                }
            }

            Section("Files") {
                ForEach(files) { file in
                    let fileItem = LibraryItem.file(file, in: item.project)
                    LibraryRow(item: fileItem, store: store, details: nil, name: file.name, detail: fileLine(file),
                               isOpening: opener.opening == file.url, open: { open(file) }, getInfo: { info = fileItem })
                        .contextMenu {
                            LibraryItemMenu(item: fileItem, open: { open(file) }, getInfo: { info = fileItem }, printAgain: { printing = $0 })
                        }
                        .swipeActions(edge: .trailing) {
                            Button("Get Info", systemImage: "info.circle") { info = fileItem }.tint(tintColor)
                        }
                }
            }

            if let url = FilesApp.url(showing: folderURL) {
                Section {
                    Button("Show in Files", systemImage: "folder") { openURL(url) }
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.horizontal, readableMargin, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { if let project = item.project { await details.load([project], location: store.location(of:)) } }
        .sheet(item: $printing) { file in
            NavigationStack { PrintAgainView(file: file, location: store.location(of: file.url)) }
        }
        .libraryOpening(opener)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Get Info", systemImage: "info.circle") { info = item }
            }
        }
        .inspector(isPresented: Binding(get: { info != nil }, set: { if !$0 { info = nil } })) {
            if let info {
                NavigationStack {
                    LibraryInfoView(item: info, store: store, opener: opener) { self.info = nil }
                }
                .inspectorColumnWidth(min: 300, ideal: 340, max: 420)
                .presentationDetents([.medium, .large])
            }
        }
    }

    /// Every file, by folder then name, as the scanner ordered them.
    private var files: [ProjectFile] { item.files }

    /// "v2 · G-code · 1.2 MB": where in the project, the kind and the size.
    private func fileLine(_ file: ProjectFile) -> String {
        var parts: [String] = []
        if !file.folder.isEmpty { parts.append(file.folder.replacingOccurrences(of: "/", with: " › ")) }
        parts.append(file.kindName)
        if let size = file.size { parts.append(size.formatted(.byteCount(style: .file))) }
        if file.isInCloudOnly { parts.append(String(localized: "In iCloud")) }
        return parts.joined(separator: " · ")
    }

    /// A tap on a file: its 3D view, or Get Info when it has none.
    private func open(_ file: ProjectFile) {
        if file.opensIn3D {
            opener.open(file, title: item.name, store: store, workspace: openWorkspace)
        } else {
            info = .file(file, in: item.project)
        }
    }

    @State private var width: CGFloat = 0

    /// Keeps the page to a readable width on a wide iPad window.
    private var readableMargin: CGFloat { max(0, (width - 760) / 2) }

    private var folderURL: URL {
        switch item {
        case .folder(let group): group.url
        case .project(let project): project.url
        case .file(let file, _): file.url.deletingLastPathComponent()
        }
    }

    /// "Twisted Vase.stl · 586 KB", or how many models when there are several.
    private var fileLine: String? {
        let models = item.files.filter { $0.kind == .model }
        if models.count == 1, let model = models.first {
            return [model.name, model.size.map { $0.formatted(.byteCount(style: .file)) }].compactMap(\.self).joined(separator: " · ")
        }
        if models.count > 1 { return String(localized: "\(models.count) models") }
        if let file = item.files.first, item.files.count == 1 {
            return [file.name, file.size.map { $0.formatted(.byteCount(style: .file)) }].compactMap(\.self).joined(separator: " · ")
        }
        return nil
    }

    @ViewBuilder private var sliceButton: some View {
        Group {
            if sliceable.count == 1, let file = sliceable.first {
                Button { open(file) } label: { sliceLabel }
            } else {
                Menu {
                    ForEach(sliceable) { file in
                        Button(file.url.deletingPathExtension().lastPathComponent) { open(file) }
                    }
                } label: {
                    sliceLabel
                }
            }
        }
        .actionButton(.primary, fillsWidth: true)
        .disabled(opener.opening != nil)
        .listRowInsets(EdgeInsets(top: Tokens.Spacing.s, leading: Tokens.Spacing.l, bottom: Tokens.Spacing.s, trailing: Tokens.Spacing.l))
        .accessibilityHint("Opens it on a plate")
    }

    private var sliceLabel: some View {
        Group {
            if let opening = opener.opening {
                Label {
                    Text(sliceable.first { $0.url == opening }?.isInCloudOnly == true ? "Downloading from iCloud…" : "Opening…")
                } icon: {
                    ProgressView()
                }
            } else {
                Label("Slice", systemImage: "square.stack.3d.up")
            }
        }
        .frame(maxWidth: .infinity)
    }

}

/// One print in words: "3 h 12 m · 12 g · 0.20 mm", "Workshop · sliced 10 Dec", and Print Again.
struct PrintRecordRow: View {
    let file: ProjectFile
    let record: ProjectDetails.Print?
    let store: ProjectsStore
    let printAgain: () -> Void
    @State private var metadata: GCodeDocument.Metadata?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    text
                    button
                }
            } else {
                HStack(spacing: Tokens.Spacing.m) {
                    text
                    Spacer(minLength: 0)
                    button
                }
            }
        }
        .task(id: file.url) { metadata = await store.metadata(for: file) }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(headline).monospacedDigit()
            Text(subline).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var button: some View {
        Button("Print Again", systemImage: "arrow.clockwise", action: printAgain)
            .actionButton(.secondary)
    }

    private var headline: String {
        var parts: [String] = []
        if let duration = record?.duration ?? metadata?.estimatedDuration {
            parts.append(duration.formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2)))
        }
        if let grams = record?.grams ?? metadata?.filamentGrams {
            parts.append(grams.formatted(.number.precision(.fractionLength(grams < 10 ? 1 : 0))) + " g")
        }
        if let layer = metadata?.layerHeight {
            parts.append(layer.formatted(.number.precision(.fractionLength(2))) + " mm")
        }
        return parts.isEmpty ? file.name : parts.joined(separator: " · ")
    }

    private var subline: String {
        var parts: [String] = []
        if let printer = record?.printer { parts.append(printer) }
        if let date = record?.created ?? file.modified {
            parts.append(String(localized: "sliced \(date.formatted(.dateTime.day().month()))"))
        }
        if file.isInCloudOnly { parts.append(String(localized: "In iCloud")) }
        return parts.joined(separator: " · ")
    }
}

struct CaptureRow: View {
    let capture: ProjectDetails.Capture

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(capture.description.isEmpty ? String(localized: "Capture") : capture.description).lineLimit(2)
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "camera.viewfinder")
        }
        .accessibilityElement(children: .combine)
    }

    private var summary: String {
        var parts: [String] = []
        parts.append(capture.photos == 1 ? String(localized: "1 photo") : String(localized: "\(capture.photos) photos"))
        if capture.dimensions > 0 {
            parts.append(capture.dimensions == 1 ? String(localized: "1 measurement") : String(localized: "\(capture.dimensions) measurements"))
        }
        parts.append(capture.created.formatted(.dateTime.day().month()))
        return parts.joined(separator: " · ")
    }
}
