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
final class ThumbnailProvider: QLThumbnailProvider {
    static let maxTriangles = 40_000

    override func provideThumbnail(for request: QLFileThumbnailRequest, _ handler: @escaping (QLThumbnailReply?, (any Error)?) -> Void) {
        let size = request.maximumSize
        let pixels = max(32, min(1024, Int(max(size.width, size.height) * request.scale)))
        guard let image = Self.image(for: request.fileURL, pixels: pixels) else {
            handler(nil, CocoaError(.fileReadCorruptFile))
            return
        }
        // Fit the (possibly non-square) picture inside the requested size.
        let aspect = CGFloat(image.width) / CGFloat(max(image.height, 1))
        let fitted = aspect >= size.width / max(size.height, 1)
            ? CGSize(width: size.width, height: size.width / aspect)
            : CGSize(width: size.height * aspect, height: size.height)
        handler(QLThumbnailReply(contextSize: fitted) { context in
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(origin: .zero, size: fitted))
            return true
        }, nil)
    }

    static func image(for url: URL, pixels: Int) -> CGImage? {
        switch url.pathExtension.lowercased() {
        case "gcode", "gco", "g":
            return gcode(url, pixels: pixels)
        case "3mf":
            if let data = ThreeMFThumbnail.embedded(contentsOf: url), let image = decode(data) { return image }
            return model(url, pixels: pixels)
        default:
            return model(url, pixels: pixels)
        }
    }

    static func model(_ url: URL, pixels: Int) -> CGImage? {
        guard let model = try? PreviewModelLoader.load(contentsOf: url, maxTriangles: maxTriangles,
                                                              readLimit: PreviewModelLoader.thumbnailReadLimit) else { return nil }
        return ModelSnapshot.render(model.mesh, pixels: min(pixels, ModelSnapshot.thumbnailPixels))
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
