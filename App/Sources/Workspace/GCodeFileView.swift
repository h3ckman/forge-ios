// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import GCodeKit
import GCodeKitUI
import ProjectStore

/// A G-code file opened from Files ("Open in Forge") or from Library: the toolpath with its
/// layer and move sliders, and what the slicer wrote about time and filament.
struct OpenedGCode: Identifiable, Equatable {
    let url: URL
    /// The Library folder it's in, whose security scope reaches it; `nil` for a file another
    /// app handed over (its own URL carries the scope).
    var location: ProjectLocation?
    var id: URL { url }
}

struct GCodeFileView: View {
    let file: OpenedGCode
    @State private var state: LoadState = .loading
    @Environment(\.dismiss) private var dismiss

    enum LoadState {
        case loading
        case loaded(GCodeDocument)
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ForgeGCodePalette.canvasBackground.ignoresSafeArea()
                switch state {
                case .loading:
                    ProgressView("Reading the G-code…").tint(.white).foregroundStyle(.white)
                case .loaded(let document):
                    GCodePreview(document: document)
                        .gcodePreviewPalette(ForgeGCodePalette.dark)
                        .accessibilityLabel("G-code preview")
                        .safeAreaInset(edge: .top) { facts(document.metadata) }
                case .failed(let message):
                    ContentUnavailableView("Can't show this G-code", systemImage: "exclamationmark.triangle",
                                           description: Text(message))
                }
            }
            .navigationTitle(file.url.lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .task { await load() }
    }

    @ViewBuilder private func facts(_ metadata: GCodeDocument.Metadata) -> some View {
        let lines = GCodeFacts.lines(metadata)
        if !lines.isEmpty {
            VStack(spacing: 2) { ForEach(lines, id: \.self) { Text($0) } }
                .font(.callout.monospacedDigit())
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .glassEffect(in: .rect(cornerRadius: 14))
                .padding(.top, 8)
                .accessibilityElement(children: .combine)
        }
    }

    private func load() async {
        let url = file.url
        do {
            if let location = file.location {
                let data = try await FolderAccess.read(url, in: location) { try Data(contentsOf: $0) }
                state = .loaded(await Task.detached(priority: .userInitiated) { GCodeDocument(data: data) }.value)
                return
            }
            let document = try await Task.detached(priority: .userInitiated) {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                return try await GCodeDocument(contentsOf: url)
            }.value
            state = .loaded(document)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}
