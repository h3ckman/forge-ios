// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Foundation
import Sampo3D
import Sampo3DFormats
import Synchronization
import simd

/// Still pictures of a mesh from the three-quarter view, drawn by Sampo3D's CPU renderer
/// (`ViewportSnapshot`, forge D-52): no GPU, so it runs anywhere, a Quick Look thumbnail
/// extension included. The mesh should already be reduced (`PreviewMesh.reduce`).
///
/// `ViewportSnapshot` draws 2×2 samples a pixel and keeps 20 bytes a sample while it draws:
/// about 21 MB at 512 pixels a side and 84 MB at 1024.
public enum ModelSnapshot {
    /// 35° round to the left of the front.
    public static let yaw: Float = -35 * .pi / 180
    /// 28° above the bed.
    public static let pitch: Float = 28 * .pi / 180
    /// The model's color when none is given (sRGB, 0…1).
    public static let color: SIMD3<Double> = [0.62, 0.66, 0.72]
    /// The largest side a thumbnail is drawn at, scaled up where a larger one is asked for:
    /// thumbnails draw several at a time, or in an extension with little memory.
    public static let thumbnailPixels = 512

    /// How many pictures this process has finished drawing. Views draw them off the main
    /// actor, so a snapshot test waits for this to grow before it takes its picture (tests
    /// only, through `@testable import`).
    static var finishedCount: Int { finished.withLock { $0 } }
    private static let finished = Mutex(0)

    /// `mesh` drawn `pixels` wide and high on a transparent ground, in `color` (sRGB, 0…1).
    public static func render(_ mesh: TriangleMesh, pixels: Int, color: SIMD3<Double> = color) -> CGImage? {
        guard pixels > 0, !mesh.isEmpty else { return nil }
        var style = ViewportSnapshot.Style()
        style.defaultColor = linear(color)
        let part = ViewportMesh.Part(positions: mesh.positions, indices: mesh.indices)
        let image = ViewportSnapshot.render([ViewportSnapshot.Item(part)], width: pixels, height: pixels,
                                            camera: camera(fitting: mesh.bounds), style: style).cgImage
        finished.withLock { $0 += 1 }
        return image
    }

    /// A camera that shows `bounds` whole in a square picture, from the three-quarter view or
    /// the angles given.
    public static func camera(fitting bounds: Box3, yaw: Float = yaw, pitch: Float = pitch) -> ViewportCamera {
        ViewportCamera.fitting(bounds.viewportBounds, aspectRatio: 1, yaw: yaw, pitch: pitch)
    }

    /// Linear RGBA from sRGB components, as Sampo3D's renderers take colors.
    static func linear(_ c: SIMD3<Double>) -> SIMD4<Float> {
        func l(_ v: Double) -> Float { Float(v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) }
        return SIMD4(l(c.x), l(c.y), l(c.z), 1)
    }
}
