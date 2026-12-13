// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import UIKit
import GCodeKit
import ProjectFormat
import ModelViewer

/// One project: its models and G-code, by folder (iterations, slices, `stl/`, …).
struct ProjectDetailView: View {
    let project: Project
    let store: ProjectsStore
    @Environment(\.openWorkspace) private var openWorkspace
    @State private var opening: URL?
    @State private var openError: String?

    var body: some View {
        List {
            ForEach(sections, id: \.folder) { section in
                Section {
                    ForEach(section.files) { file in
                        if file.kind == .model, MeshImport.supportedExtensions.contains(file.url.pathExtension.lowercased()) {
                            Button { open(file) } label: {
                                FileRow(file: file, store: store, activity: opening == file.url
                                        ? (file.isInCloudOnly ? "Downloading from iCloud…" : "Opening…") : nil)
                            }
                            .tint(.primary)
                            .accessibilityHint("Opens it on a plate in the Workspace")
                        } else {
                            FileRow(file: file, store: store)
                        }
                    }
                } header: {
                    Text(section.folder.isEmpty ? "In the project folder" : section.folder)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
        }
        .alert("Couldn't open the model", isPresented: Binding(get: { openError != nil }, set: { if !$0 { openError = nil } })) {
            Button("OK") { openError = nil }
        } message: {
            Text(openError ?? "")
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func open(_ file: ProjectFile) {
        guard opening == nil else { return }
        opening = file.url
        Task {
            defer { opening = nil }
            do {
                openWorkspace.with(try await store.models(in: file), title: project.name,
                                  destination: SliceDestination(location: store.location(of: file.url), modelFile: file.url))
            } catch {
                openError = error.localizedDescription
            }
        }
    }

    /// Files grouped by folder. Folders with G-code (iterations, slices: what gets reprinted)
    /// come first, newest first; then the model folders, by name.
    private var sections: [(folder: String, files: [ProjectFile])] {
        var result: [(folder: String, files: [ProjectFile])] = []
        for file in project.files {
            if result.last?.folder == file.folder {
                result[result.count - 1].files.append(file)
            } else {
                result.append((file.folder, [file]))
            }
        }
        func hasGCode(_ s: (folder: String, files: [ProjectFile])) -> Bool { s.files.contains { $0.kind == .gcode } }
        func newest(_ s: (folder: String, files: [ProjectFile])) -> Date { s.files.compactMap(\.modified).max() ?? .distantPast }
        return result.sorted { a, b in
            if hasGCode(a) != hasGCode(b) { return hasGCode(a) }
            guard hasGCode(a) else {
                return a.folder.localizedStandardCompare(b.folder) == .orderedAscending
            }
            let (da, db) = (newest(a), newest(b))
            if abs(da.timeIntervalSince(db)) > 60 { return da > db }
            return a.folder.localizedStandardCompare(b.folder) == .orderedDescending  // v3b before v1
        }
    }
}

/// A model or G-code file. G-code shows the slicer's estimates and preview, read lazily.
struct FileRow: View {
    let file: ProjectFile
    let store: ProjectsStore
    /// What's happening to the file (opening, downloading), shown with a spinner.
    var activity: LocalizedStringKey?
    @State private var metadata: GCodeDocument.Metadata?
    @State private var loaded = false
    @State private var inCloudOnly = false
    @State private var downloading = false

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            preview
                .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                .background(.quaternary, in: .rect(cornerRadius: Tokens.Radius.m))
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(file.name).lineLimit(2).truncationMode(.middle)
                Text(detail).font(.caption).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
                if let activity = activity ?? (downloading ? "Downloading from iCloud…" : nil) {
                    Label { Text(activity) } icon: { ProgressView().controlSize(.small) }
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if inCloudOnly && file.kind == .gcode && !downloading {
                // Only on request: reading an iCloud placeholder downloads the whole file.
                Button("Download", systemImage: "icloud.and.arrow.down") {
                    Task {
                        downloading = true
                        metadata = await store.metadata(for: file, download: true)
                        inCloudOnly = metadata == nil && !store.isOnDevice(file)
                        downloading = false
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            }
        }
        .task(id: file.url) {
            guard !loaded else { return }
            inCloudOnly = file.isInCloudOnly
            if file.kind == .gcode { metadata = await store.metadata(for: file) }
            loaded = true
        }
    }

    @ViewBuilder private var preview: some View {
        if let thumbnail = metadata?.largestThumbnail, thumbnail.format != .qoi,
           let image = UIImage(data: thumbnail.data) {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Image(systemName: file.kind == .gcode ? "doc.text" : "cube.transparent")
                .foregroundStyle(.secondary)
        }
    }

    private var detail: String {
        var parts: [String] = []
        if file.kind == .gcode {
            if let metadata {
                if let duration = metadata.estimatedDuration {
                    parts.append(duration.formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2)))
                }
                if let grams = metadata.filamentGrams {
                    parts.append(grams.formatted(.number.precision(.fractionLength(grams < 10 ? 1 : 0))) + " g")
                } else if let millimeters = metadata.filamentMillimeters {
                    parts.append((millimeters / 1000).formatted(.number.precision(.fractionLength(1))) + " m")
                }
                if let layer = metadata.layerHeight {
                    parts.append(layer.formatted(.number.precision(.fractionLength(2))) + " mm")
                }
            } else if inCloudOnly {
                parts.append("In iCloud")
            } else if !loaded {
                parts.append("G-code")
            }
        } else {
            parts.append(file.url.pathExtension.uppercased())
            if inCloudOnly { parts.append("In iCloud") }
        }
        if let size = file.size { parts.append(size.formatted(.byteCount(style: .file))) }
        return parts.joined(separator: " · ")
    }
}
