// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import GCodeKitUI
import ModelViewer
import ModelViewerWGPU
import QuickLook
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Quick Look's preview of STL, 3MF, OBJ and G-code files in Files, Mail and Messages: the
/// model to turn and zoom with its size, or the G-code toolpath with the slicer's time and
/// filament. Large files are reduced (models) or summarized (G-code) to stay within the
/// extension's memory, and each request logs its memory (`QuickLookMemory`). Its words are in
/// the Preview table (`Preview.xcstrings`).
final class PreviewViewController: UIViewController, QLPreviewingController {
    /// Triangles kept for the interactive model: a bigger file is reduced while it's read
    /// (Sampo3D's budgeted read), never refused.
    nonisolated static let maxTriangles = 300_000
    /// G-code up to this size is parsed for the 3D toolpath (about 40 bytes a move to parse,
    /// 28 on the GPU); larger files show their header and thumbnail.
    nonisolated static let maxPreviewedGCodeBytes = 48 * 1024 * 1024

    private var host: UIHostingController<AnyView>?
    private var memory: QuickLookMemory?

    func preparePreviewOfFile(at url: URL) async throws {
        let memory = QuickLookMemory("preview", file: url)
        self.memory = memory
        let content: Content
        do {
            content = try await Task.detached(priority: .userInitiated) { try Self.load(url) }.value
        } catch {
            memory.end(QuickLookMemory.outcome(error))
            throw error
        }
        switch content {
        case .model(let model):
            memory.end(QuickLookMemory.outcome(fileTriangles: model.fileTriangleCount, drawnTriangles: model.mesh.triangleCount))
        case .gcode(let document, _, _):
            memory.end(document == nil ? "G-code summary" : "G-code")
        }
        let view = AnyView(PreviewRoot(content: content, fileName: url.lastPathComponent))
        let host = UIHostingController(rootView: view)
        addChild(host)
        host.view.frame = self.view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(host.view)
        host.didMove(toParent: self)
        self.host = host
    }

    /// The model goes to the GPU after the preview is prepared, so the peak that counts it is
    /// logged as the preview closes.
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        memory?.end("closed")
    }

    enum Content: Sendable {
        case model(PreviewModel)
        case gcode(GCodeDocument?, GCodeDocument.Metadata, fileBytes: Int)
    }

    nonisolated static func load(_ url: URL) throws -> Content {
        let ext = url.pathExtension.lowercased()
        if ["gcode", "gco", "g"].contains(ext) {
            let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            let metadata = try GCodeDocument.metadata(contentsOf: url)
            guard bytes <= maxPreviewedGCodeBytes else { return .gcode(nil, metadata, fileBytes: bytes) }
            let document = GCodeDocument(data: try Data(contentsOf: url, options: .alwaysMapped))
            return .gcode(document, document.metadata.thumbnails.isEmpty ? metadata : document.metadata, fileBytes: bytes)
        }
        return .model(try PreviewModelLoader.load(contentsOf: url, targetTriangles: maxTriangles))
    }
}

private struct PreviewRoot: View {
    let content: PreviewViewController.Content
    let fileName: String

    var body: some View {
        ZStack {
            ForgeGCodePalette.canvasBackground.ignoresSafeArea()
            switch content {
            case .model(let model):
                ModelView(model: model, background: ForgeGCodePalette.canvasBackground)
                    .ignoresSafeArea()
            case .gcode(let document?, _, _):
                GCodePreview(document: document)
                    .gcodePreviewPalette(ForgeGCodePalette.dark)
                    .gcodePreviewControls(.hidden)
                    .ignoresSafeArea()
            case .gcode(nil, let metadata, let bytes):
                LargeGCodeView(metadata: metadata, fileBytes: bytes)
            }
        }
        .overlay(alignment: .bottom) { FileFacts(content: content).padding() }
        .environment(\.colorScheme, .dark)
    }
}

/// The facts under the preview: size for models; time, filament, layers and printer for G-code.
private struct FileFacts: View {
    let content: PreviewViewController.Content

    var body: some View {
        let lines = Self.lines(for: content)
        if !lines.isEmpty {
            VStack(spacing: 2) {
                ForEach(lines, id: \.self) { Text($0) }
            }
            .font(.callout.monospacedDigit())
            .multilineTextAlignment(.center)
            .padding(.horizontal, Tokens.Spacing.l)
            .padding(.vertical, Tokens.Spacing.m)
            .glassEffect(in: .rect(cornerRadius: Tokens.Radius.xl))
            .accessibilityElement(children: .combine)
        }
    }

    static func lines(for content: PreviewViewController.Content) -> [String] {
        switch content {
        case .model(let model):
            var lines = [SizeText.millimetres(model.size)]
            let triangles = model.fileTriangleCount.formatted()
            if model.objectCount > 1 {
                lines.append(String(localized: "\(model.objectCount) objects · \(triangles) triangles", table: "Preview",
                                    comment: "Quick Look: a model's objects and triangles"))
            } else {
                lines.append(String(localized: "\(triangles) triangles", table: "Preview", comment: "Quick Look: a model's triangles"))
            }
            return lines
        case .gcode(_, let metadata, _):
            return GCodeFacts.lines(metadata)
        }
    }
}

/// G-code too big to draw in Quick Look: its embedded picture, if any, and a pointer to Forge.
private struct LargeGCodeView: View {
    let metadata: GCodeDocument.Metadata
    let fileBytes: Int

    var body: some View {
        VStack(spacing: 16) {
            if let image = GCodeThumbnail.embedded(metadata) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFit()
                    .frame(maxWidth: 360, maxHeight: 360)
            } else {
                Image(systemName: "printer.filled.and.paper")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.secondary)
            }
            Text("\(ByteCountFormatter.string(fromByteCount: Int64(fileBytes), countStyle: .file)) of G-code. Open it in Thingforge to see every layer.",
                 tableName: "Preview", comment: "Quick Look: G-code too big to draw; its size")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding(.bottom, 80)
    }
}
