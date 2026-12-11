// SPDX-License-Identifier: MPL-2.0
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Readies an imported photo (from Photos or Files) for `PhotogrammetrySession`, which reads a
/// folder by file extension and accepts HEIC, JPEG and PNG up to a per-device size.
///
/// A library photo can arrive as HEIC, JPEG, PNG, ProRAW DNG or another format, and the
/// extension the picker suggests needn't match its bytes. HEIC and JPEG within the size
/// limit keep their original bytes, under the extension their contents say. Everything else
/// is re-encoded as HEIC (JPEG where there's no HEIC encoder), scaled to fit the limit, with
/// the camera metadata (focal length, orientation) that reconstruction uses.
public enum PhotoPreparation {
    public enum Failure: Error, Equatable, Sendable {
        /// The data isn't an image ImageIO can read.
        case notAnImage
        /// The image couldn't be re-encoded.
        case couldNotEncode
    }

    public struct Prepared: Sendable {
        public let data: Data
        /// `heic`, `jpg` or `png`: what the bytes are.
        public let fileExtension: String
        /// Longest side in pixels.
        public let longestSide: Int
    }

    /// Prepares `data`; `maxDimension` caps the longest side (nil: no cap).
    public static func prepare(_ data: Data, maxDimension: Int? = nil) throws -> Prepared {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { throw Failure.notAnImage }
        let index = CGImageSourceGetPrimaryImageIndex(source)
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
              width > 0, height > 0 else { throw Failure.notAnImage }
        let longest = max(width, height)
        let type = (CGImageSourceGetType(source) as String?).flatMap(UTType.init)
        let fits = maxDimension.map { longest <= $0 } ?? true

        if fits, let type, let ext = keptExtension(for: type) {
            return Prepared(data: data, fileExtension: ext, longestSide: longest)
        }

        let target = min(longest, maxDimension ?? longest)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: target,
            // Pixels stay as stored; the orientation travels in the metadata.
            kCGImageSourceCreateThumbnailWithTransform: false,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else {
            throw Failure.notAnImage
        }
        var metadata = properties
        for key in [kCGImagePropertyPixelWidth, kCGImagePropertyPixelHeight, kCGImagePropertyDepth,
                    kCGImagePropertyHasAlpha, kCGImagePropertyColorModel, kCGImagePropertyProfileName] {
            metadata.removeValue(forKey: key)
        }
        if var exif = metadata[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            exif[kCGImagePropertyExifPixelXDimension] = image.width
            exif[kCGImagePropertyExifPixelYDimension] = image.height
            metadata[kCGImagePropertyExifDictionary] = exif
        }
        metadata[kCGImageDestinationLossyCompressionQuality] = 0.9

        for (outType, ext) in [(UTType.heic, "heic"), (UTType.jpeg, "jpg")] {
            let out = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(out, outType.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
            if CGImageDestinationFinalize(destination) {
                return Prepared(data: out as Data, fileExtension: ext, longestSide: max(image.width, image.height))
            }
        }
        throw Failure.couldNotEncode
    }

    /// Formats kept byte for byte, with the extension reconstruction expects for them.
    static func keptExtension(for type: UTType) -> String? {
        if type.conforms(to: .heic) || type.conforms(to: .heif) { return "heic" }
        if type.conforms(to: .jpeg) { return "jpg" }
        return nil
    }
}
