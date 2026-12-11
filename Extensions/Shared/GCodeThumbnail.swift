// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Foundation
import GCodeKit
import ImageIO
import ModelViewer
import simd

/// Pictures of G-code files for Quick Look: the thumbnail the slicer embedded when there is
/// one, else the toolpath drawn with Core Graphics in the feature colors.
enum GCodeThumbnail {
    /// G-code files up to this size are parsed whole to draw them; larger ones show their
    /// embedded thumbnail or nothing, so a thumbnail extension stays within its memory.
    static let maxDrawnFileBytes = 24 * 1024 * 1024

    /// The largest embedded thumbnail, decoded (PNG, JPEG or QOI).
    static func embedded(_ metadata: GCodeDocument.Metadata) -> CGImage? {
        let thumbnails = metadata.thumbnails.sorted { $0.width * $0.height > $1.width * $1.height }
        for thumbnail in thumbnails {
            if let image = decode(thumbnail) { return image }
        }
        return nil
    }

    static func decode(_ thumbnail: GCodeDocument.Thumbnail) -> CGImage? {
        switch thumbnail.format {
        case .png, .jpeg:
            guard let source = CGImageSourceCreateWithData(thumbnail.data as CFData, nil) else { return nil }
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        case .qoi:
            return QOI.decode(thumbnail.data)
        }
    }

    /// The printed lines from a three-quarter view, bottom layers first so upper ones cover
    /// them; at most `maxSegments` lines, spread evenly over the print.
    static func render(_ document: GCodeDocument, pixels: Int, maxSegments: Int = 250_000) -> CGImage? {
        var bounds = Box3.empty
        var extrusions = 0
        for move in document.moves where move.kind == .extrusion {
            bounds.formUnion(SIMD3<Double>(move.start))
            bounds.formUnion(SIMD3<Double>(move.end))
            extrusions += 1
        }
        guard extrusions > 0, pixels > 0,
              let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let size = CGSize(width: pixels, height: pixels)
        let camera = MeshThumbnail.framing(bounds, yaw: -35 * .pi / 180, pitch: 35 * .pi / 180)
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.setLineCap(.round)
        let stride = max(1, extrusions / maxSegments)
        let mmPerPixel = camera.worldPerPoint(atDepth: camera.distance, viewportHeight: Double(pixels))
        var n = 0
        for layer in document.layers {
            for move in layer.moves where move.kind == .extrusion {
                n += 1
                guard n % stride == 0,
                      let a = camera.project(SIMD3<Double>(move.start), viewport: size),
                      let b = camera.project(SIMD3<Double>(move.end), viewport: size) else { continue }
                let c = ForgeGCodePalette.rgb(move.feature)
                context.setStrokeColor(CGColor(srgbRed: c.x, green: c.y, blue: c.z, alpha: 1))
                context.setLineWidth(max(0.5, CGFloat(Double(max(move.width, 0.4)) / mmPerPixel)))
                context.beginPath()
                context.move(to: a.point)
                context.addLine(to: b.point)
                context.strokePath()
            }
        }
        return context.makeImage()
    }
}

/// The "Quite OK Image" format, decoded from its specification (qoiformat.org), which
/// PrusaSlicer uses for some printers' thumbnails.
enum QOI {
    static func decode(_ data: Data) -> CGImage? {
        let bytes = [UInt8](data)
        guard bytes.count >= 22, bytes[0] == 0x71, bytes[1] == 0x6F, bytes[2] == 0x69, bytes[3] == 0x66 else { return nil }
        func u32(_ i: Int) -> Int { Int(bytes[i]) << 24 | Int(bytes[i + 1]) << 16 | Int(bytes[i + 2]) << 8 | Int(bytes[i + 3]) }
        let width = u32(4), height = u32(8)
        guard width > 0, height > 0, width * height <= 4096 * 4096 else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        var seen = [SIMD4<UInt8>](repeating: .zero, count: 64)
        var px = SIMD4<UInt8>(0, 0, 0, 255)
        var p = 14, run = 0
        for i in 0..<(width * height) {
            if run > 0 {
                run -= 1
            } else if p < bytes.count - 8 {
                let b = bytes[p]; p += 1
                if b == 0xFE {
                    px = SIMD4(bytes[p], bytes[p + 1], bytes[p + 2], px.w); p += 3
                } else if b == 0xFF {
                    px = SIMD4(bytes[p], bytes[p + 1], bytes[p + 2], bytes[p + 3]); p += 4
                } else {
                    switch b >> 6 {
                    case 0: px = seen[Int(b)]
                    case 1:
                        px.x &+= (b >> 4 & 3) &- 2
                        px.y &+= (b >> 2 & 3) &- 2
                        px.z &+= (b & 3) &- 2
                    case 2:
                        let b2 = bytes[p]; p += 1
                        let dg = (b & 0x3F) &- 32
                        px.x &+= dg &- 8 &+ (b2 >> 4)
                        px.y &+= dg
                        px.z &+= dg &- 8 &+ (b2 & 0x0F)
                    default: run = Int(b & 0x3F)
                    }
                }
                let hash = (Int(px.x) * 3 + Int(px.y) * 5 + Int(px.z) * 7 + Int(px.w) * 11) % 64
                seen[hash] = px
            }
            // Premultiplied for Core Graphics.
            let a = UInt16(px.w)
            pixels[i * 4] = UInt8(UInt16(px.x) * a / 255)
            pixels[i * 4 + 1] = UInt8(UInt16(px.y) * a / 255)
            pixels[i * 4 + 2] = UInt8(UInt16(px.z) * a / 255)
            pixels[i * 4 + 3] = px.w
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
