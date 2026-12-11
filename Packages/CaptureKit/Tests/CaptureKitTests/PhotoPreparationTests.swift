// SPDX-License-Identifier: MPL-2.0
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import CaptureKit

@Suite("Preparing imported photos")
struct PhotoPreparationTests {
    static func image(width: Int, height: Int) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(red: 0.8, green: 0.3, blue: 0.1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    static func encoded(_ type: UTType, width: Int, height: Int, focalLength: Double? = nil) -> Data {
        let out = NSMutableData()
        let destination = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil)!
        var properties: [CFString: Any] = [:]
        if let focalLength {
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifFocalLength: focalLength]
        }
        CGImageDestinationAddImage(destination, image(width: width, height: height), properties as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return out as Data
    }

    static func size(of data: Data) -> (Int, Int, UTType?) {
        let source = CGImageSourceCreateWithData(data as CFData, nil)!
        let p = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
        return ((p[kCGImagePropertyPixelWidth] as! NSNumber).intValue, (p[kCGImagePropertyPixelHeight] as! NSNumber).intValue,
                (CGImageSourceGetType(source) as String?).flatMap(UTType.init))
    }

    @Test("A JPEG within the limit keeps its bytes, named .jpg whatever the picker said")
    func keepsJPEG() throws {
        let data = Self.encoded(.jpeg, width: 400, height: 300)
        let prepared = try PhotoPreparation.prepare(data, maxDimension: 4096)
        #expect(prepared.data == data)
        #expect(prepared.fileExtension == "jpg")
        #expect(prepared.longestSide == 400)
    }

    @Test("A PNG is re-encoded so its bytes and extension agree")
    func reencodesPNG() throws {
        let prepared = try PhotoPreparation.prepare(Self.encoded(.png, width: 320, height: 200), maxDimension: nil)
        #expect(["heic", "jpg"].contains(prepared.fileExtension))
        let (w, h, type) = Self.size(of: prepared.data)
        #expect(w == 320 && h == 200)
        #expect(type == (prepared.fileExtension == "heic" ? .heic : .jpeg))
    }

    @Test("A photo larger than the device's limit is scaled to fit, keeping its camera data")
    func scalesDown() throws {
        let data = Self.encoded(.jpeg, width: 1200, height: 900, focalLength: 6.86)
        let prepared = try PhotoPreparation.prepare(data, maxDimension: 600)
        let (w, h, _) = Self.size(of: prepared.data)
        #expect(max(w, h) == 600 && prepared.longestSide == 600)
        #expect(abs(Double(w) / Double(h) - 4.0 / 3.0) < 0.01)
        let source = CGImageSourceCreateWithData(prepared.data as CFData, nil)!
        let p = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
        let exif = p[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect((exif?[kCGImagePropertyExifFocalLength] as? NSNumber)?.doubleValue == 6.86)
    }

    @Test("Data that isn't an image is refused")
    func refusesNonImage() {
        #expect(throws: PhotoPreparation.Failure.notAnImage) {
            try PhotoPreparation.prepare(Data("not a photo".utf8))
        }
    }
}
