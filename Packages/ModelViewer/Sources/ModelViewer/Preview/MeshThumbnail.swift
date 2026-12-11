// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Foundation
import simd

/// Draws a mesh into a still image with Core Graphics: flat-shaded triangles, far to near
/// (painter's order), from the canvas's three-quarter view. No GPU, so it runs anywhere,
/// including a Quick Look thumbnail extension with little memory and no Metal device.
public enum MeshThumbnail {
    public struct Style: Sendable {
        /// The model's base color (sRGB, 0…1).
        public var color: SIMD3<Double>
        /// Filled behind the model; `nil` leaves the image transparent.
        public var background: SIMD3<Double>?
        public var yaw: Double
        public var pitch: Double

        public init(color: SIMD3<Double> = [0.62, 0.66, 0.72], background: SIMD3<Double>? = nil,
                    yaw: Double = -35 * .pi / 180, pitch: Double = 28 * .pi / 180) {
            self.color = color
            self.background = background
            self.yaw = yaw
            self.pitch = pitch
        }
    }

    /// The image, `pixels` wide and high. The mesh should already be reduced
    /// (`PreviewMesh.reduce`); a few tens of thousands of triangles draw in well under a second.
    public static func render(_ mesh: TriangleMesh, pixels: Int, style: Style = Style()) -> CGImage? {
        guard pixels > 0, !mesh.isEmpty,
              let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let size = CGSize(width: pixels, height: pixels)
        if let bg = style.background {
            context.setFillColor(CGColor(srgbRed: bg.x, green: bg.y, blue: bg.z, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
        }
        let camera = framing(mesh.bounds, yaw: style.yaw, pitch: style.pitch)
        // Core Graphics' origin is bottom-left; the camera projects with y down.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.setShouldAntialias(true)
        context.setLineJoin(.round)

        let light = simd_normalize(camera.backward * 0.7 + camera.up * 0.5 + camera.right * -0.3)
        var faces: [(depth: Double, points: (CGPoint, CGPoint, CGPoint), shade: Double)] = []
        faces.reserveCapacity(mesh.triangleCount)
        for t in 0..<mesh.triangleCount {
            let (a, b, c) = mesh.triangle(t)
            let pa = SIMD3<Double>(a), pb = SIMD3<Double>(b), pc = SIMD3<Double>(c)
            var n = simd_cross(pb - pa, pc - pa)
            let length = simd_length(n)
            guard length > 0 else { continue }
            n /= length
            // Closed meshes: back faces are hidden by front ones; showing them would only cost time.
            guard simd_dot(n, camera.eye - pa) > 0,
                  let qa = camera.project(pa, viewport: size), let qb = camera.project(pb, viewport: size),
                  let qc = camera.project(pc, viewport: size) else { continue }
            let shade = 0.35 + 0.65 * max(0, simd_dot(n, light))
            faces.append(((qa.depth + qb.depth + qc.depth) / 3, (qa.point, qb.point, qc.point), shade))
        }
        faces.sort { $0.depth > $1.depth }
        for face in faces {
            let c = style.color * face.shade
            let color = CGColor(srgbRed: c.x, green: c.y, blue: c.z, alpha: 1)
            context.setFillColor(color)
            context.setStrokeColor(color)
            context.setLineWidth(0.6)  // closes the hairline seams between neighbours
            context.beginPath()
            context.move(to: face.points.0)
            context.addLine(to: face.points.1)
            context.addLine(to: face.points.2)
            context.closePath()
            context.drawPath(using: .fillStroke)
        }
        return context.makeImage()
    }

    /// A camera that fits `bounds` in a square viewport with a small margin.
    public static func framing(_ bounds: Box3, yaw: Double, pitch: Double, margin: Double = 1.08) -> OrbitCamera {
        var camera = OrbitCamera(target: bounds.center, yaw: yaw, pitch: pitch, distance: 1)
        let radius = max(simd_length(bounds.size) / 2, 0.5)
        camera.distance = radius * margin / sin(camera.verticalFOV / 2)
        camera.minDistance = 0
        camera.maxDistance = camera.distance * 20
        return camera
    }
}
