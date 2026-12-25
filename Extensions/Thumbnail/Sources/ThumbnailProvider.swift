// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Foundation
import ImageIO
import GCodeKit
import ModelViewer
import QuickLookThumbnailing

/// Thumbnails for STL, 3MF, OBJ and G-code in Files: the picture the slicer embedded (3MF,
/// G-code) when there is one, else the model (Sampo3D's `ViewportSnapshot`) or toolpath drawn
/// on the CPU with a small triangle budget, so even big files stay within the extension's memory.
/// Each request logs its memory (`QuickLookMemory`).
final class ThumbnailProvider: QLThumbnailProvider {
    /// Triangles a model's thumbnail is read and drawn with: a bigger file is reduced while it's
    /// read (Sampo3D's budgeted read), never refused.
    static let maxTriangles = 40_000

    override func provideThumbnail(for request: QLFileThumbnailRequest, _ handler: @escaping (QLThumbnailReply?, (any Error)?) -> Void) {
        let memory = QuickLookMemory("thumbnail", file: request.fileURL)
        let size = request.maximumSize
        let pixels = max(32, min(1024, Int(max(size.width, size.height) * request.scale)))
        let image: CGImage?
        do {
            image = try Self.image(for: request.fileURL, pixels: pixels, memory: memory)
        } catch {
            memory.end(QuickLookMemory.outcome(error))
            handler(nil, error)
            return
        }
        guard let image else {
            memory.end("no picture")
            handler(nil, CocoaError(.fileReadCorruptFile))
            return
        }
        // Fit the (possibly non-square) picture inside the requested size.
        let aspect = CGFloat(image.width) / CGFloat(max(image.height, 1))
        let fitted = aspect >= size.width / max(size.height, 1)
            ? CGSize(width: size.width, height: size.width / aspect)
            : CGSize(width: size.height * aspect, height: size.height)
        // The context is `fitted` times the scale in pixels, and its units are pixels, not points.
        let drawn = CGRect(x: 0, y: 0, width: fitted.width * request.scale, height: fitted.height * request.scale)
        handler(QLThumbnailReply(contextSize: fitted) { context in
            context.interpolationQuality = .medium
            context.draw(image, in: drawn)
            return true
        }, nil)
    }

    /// The picture for `url`; nil when there's nothing to draw. Throws when a model can't be read.
    static func image(for url: URL, pixels: Int, memory: QuickLookMemory) throws -> CGImage? {
        switch url.pathExtension.lowercased() {
        case "gcode", "gco", "g":
            let image = gcode(url, pixels: pixels)
            memory.end("G-code")
            return image
        case "3mf":
            if let data = ThreeMFThumbnail.embedded(contentsOf: url), let image = decode(data) {
                memory.end("the file's own picture")
                return image
            }
            return try model(url, pixels: pixels, memory: memory)
        default:
            return try model(url, pixels: pixels, memory: memory)
        }
    }

    static func model(_ url: URL, pixels: Int, memory: QuickLookMemory) throws -> CGImage? {
        let model = try PreviewModelLoader.load(contentsOf: url, targetTriangles: maxTriangles)
        let image = ModelSnapshot.render(model.mesh, pixels: min(pixels, ModelSnapshot.thumbnailPixels))
        memory.end(QuickLookMemory.outcome(fileTriangles: model.fileTriangleCount, drawnTriangles: model.mesh.triangleCount))
        return image
    }

    static func gcode(_ url: URL, pixels: Int) -> CGImage? {
        if let metadata = try? GCodeDocument.metadata(contentsOf: url), let image = GCodeThumbnail.embedded(metadata) {
            return image
        }
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? .max
        guard bytes <= GCodeThumbnail.maxDrawnFileBytes,
              let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return nil }
        return GCodeThumbnail.render(GCodeDocument(data: data), pixels: pixels)
    }

    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
