// SPDX-License-Identifier: AGPL-3.0-only
import CryptoKit
import QuickLookThumbnailing
import SwiftUI
import UIKit
import ForgeUI
import GCodeKit
import ModelViewer
import ProjectFormat
import ProjectStore

/// Thumbnails for Library's cards from Quick Look, which draws models and G-code through the
/// app's own thumbnail extension (`Extensions/Thumbnail`: STL, 3MF, OBJ, G-code). Cached by
/// file, modification date and size, in memory and in Caches, so a card draws once per change.
@MainActor
final class LibraryThumbnails {
    static let shared = LibraryThumbnails()

    private let memory = NSCache<NSString, UIImage>()
    private var pending: [String: Task<UIImage?, Never>] = [:]
    nonisolated static var folder: URL { URL.cachesDirectory.appendingPathComponent("LibraryThumbnails", isDirectory: true) }

    /// The image for `file` at `side` points, or `nil` if Quick Look can't draw it.
    func image(for file: ProjectFile, side: CGFloat, scale: CGFloat, in location: ProjectLocation) async -> UIImage? {
        let pixels = Int((side * scale).rounded(.up))
        let bucket = pixels <= 200 ? 200 : pixels <= 600 ? 600 : 1200
        let key = Self.key(file, bucket: bucket)
        if let image = memory.object(forKey: key as NSString) { return image }
        if let task = pending[key] { return await task.value }
        let task = Task<UIImage?, Never> {
            if let image = await Self.cached(key) { return image }
            guard let image = await Self.generate(file.url, pixels: CGFloat(bucket), location: location) else { return nil }
            await Self.store(image, key: key)
            return image
        }
        pending[key] = task
        let image = await task.value
        pending[key] = nil
        if let image { memory.setObject(image, forKey: key as NSString) }
        return image
    }

    private nonisolated static func key(_ file: ProjectFile, bucket: Int) -> String {
        let stamp = file.modified?.timeIntervalSinceReferenceDate ?? 0
        let text = "\(file.url.standardizedFileURL.path(percentEncoded: false))|\(stamp)|\(file.size ?? -1)|\(bucket)"
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private nonisolated static func cached(_ key: String) async -> UIImage? {
        await Task.detached(priority: .utility) {
            UIImage(contentsOfFile: folder.appendingPathComponent("\(key).png").path)
        }.value
    }

    private nonisolated static func store(_ image: UIImage, key: String) async {
        await Task.detached(priority: .background) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? image.pngData()?.write(to: folder.appendingPathComponent("\(key).png"), options: .atomic)
        }.value
    }

    private nonisolated static func generate(_ url: URL, pixels: CGFloat, location: ProjectLocation) async -> UIImage? {
        let scoped: Bool
        if case .chosenFolder(let root) = location { scoped = root.startAccessingSecurityScopedResource() } else { scoped = false }
        defer { if scoped { location.url.stopAccessingSecurityScopedResource() } }
        // Quick Look can take a long time to start an extension; the card doesn't wait for it.
        let quickLook = await withTaskGroup(of: UIImage?.self) { group in
            group.addTask {
                let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: pixels, height: pixels), scale: 1,
                                                           representationTypes: .thumbnail)
                return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).uiImage
            }
            group.addTask { try? await Task.sleep(for: .seconds(4)); return nil }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        if let quickLook { return quickLook }
        guard FolderAccess.isOnDevice(url, in: location) else { return nil }
        return try? await FolderAccess.read(url, in: location) { readable in drawn(readable, pixels: Int(pixels)) }
    }

    /// The same picture the thumbnail extension draws, drawn here when Quick Look has none
    /// (an extension that isn't registered yet, a file type it doesn't claim): the embedded
    /// preview of G-code and 3MF, else the mesh on the CPU with a small triangle budget.
    private nonisolated static func drawn(_ url: URL, pixels: Int) -> UIImage? {
        switch url.pathExtension.lowercased() {
        case "gcode", "gco", "g", "bgcode":
            guard let thumbnail = (try? GCodeDocument.metadata(contentsOf: url))?.largestThumbnail, thumbnail.format != .qoi else { return nil }
            return UIImage(data: thumbnail.data)
        case "3mf":
            if let data = ThreeMFThumbnail.embedded(contentsOf: url), let image = UIImage(data: data) { return image }
        default:
            break
        }
        guard let model = try? PreviewModelLoader.load(contentsOf: url, maxTriangles: 40_000,
                                                              readLimit: PreviewModelLoader.thumbnailReadLimit),
              let image = ModelSnapshot.render(model.mesh, pixels: min(pixels, ModelSnapshot.thumbnailPixels)) else { return nil }
        return UIImage(cgImage: image)
    }
}

extension EnvironmentValues {
    /// Off in snapshot tests, which draw the placeholder so references don't depend on Quick Look's timing.
    @Entry var drawsLibraryThumbnails = true
}

/// A file's Quick Look thumbnail, filling its frame, with a symbol until (or unless) it draws.
struct LibraryThumbnail: View {
    let file: ProjectFile?
    let location: ProjectLocation
    var side: CGFloat = 160
    @Environment(\.displayScale) private var scale
    @Environment(\.drawsLibraryThumbnails) private var draws
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.quaternary)
            if let image, isPhoto {
                // A capture's photo fills the frame, as Photos crops its thumbnails.
                Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
            } else if let image {
                Image(uiImage: image).resizable().scaledToFit().padding(side > 100 ? Tokens.Spacing.s : 2)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: max(16, side / 4)))
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityHidden(true)
        .task(id: file?.url) {
            guard draws, let file else { return }
            image = await LibraryThumbnails.shared.image(for: file, side: side, scale: scale, in: location)
        }
    }

    private var isPhoto: Bool {
        guard let file else { return false }
        return ["heic", "heif", "jpg", "jpeg", "png"].contains(file.url.pathExtension.lowercased())
    }

    private var symbol: String {
        guard let file else { return "folder" }
        if file.folder.hasPrefix(ProjectLayout.capturesFolder) { return "camera.viewfinder" }
        return file.kind == .gcode ? "doc.text" : "cube"
    }
}
