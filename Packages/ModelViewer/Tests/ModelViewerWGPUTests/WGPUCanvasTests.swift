// SPDX-License-Identifier: AGPL-3.0-only
#if canImport(Sampo3DRender)
import CoreGraphics
import ImageIO
import Foundation
import Testing
import Sampo3D
import Sampo3DRender
import simd
@testable import ModelViewer
@testable import ModelViewerWGPU

/// The wgpu plate (forge D-56) against the editor's rules: Sampo3D's camera, and handles where
/// `GizmoLayout` puts them. The last test draws, so it needs a GPU.
@Suite("wgpu plate") @MainActor struct WGPUCanvasTests {
    let viewport = CGSize(width: 800, height: 600)

    func editorWithCube() -> (PlateEditor, UUID) {
        let editor = PlateEditor()
        editor.viewport = viewport
        let id = editor.add([ImportedObject(name: "Cube", mesh: .box(size: [20, 20, 20]), placement: nil)])[0]
        editor.selection = id
        return (editor, id)
    }

    @Test func framesProjectLikeTheCamera() {
        let (editor, _) = editorWithCube()
        let camera = editor.displayedCamera
        let frame = WGPUCanvasScene.frame(camera, size: viewport, extent: editor.homeBounds)
        for p in [SIMD3<Float>(0, 0, 0), [235, 235, 0], [117.5, 117.5, 250], [30, 200, 40]] {
            let clip = frame.projection * frame.view * SIMD4<Float>(p, 1)
            let ndc = SIMD2(clip.x, clip.y) / clip.w
            let screen = CGPoint(x: Double(ndc.x + 1) / 2 * viewport.width, y: Double(1 - ndc.y) / 2 * viewport.height)
            let expected = camera.project(p, in: viewport)!.point
            #expect(abs(screen.x - expected.x) < 0.01 && abs(screen.y - expected.y) < 0.01)
        }
    }

    @Test func handlesSitWhereTheGizmoLayoutPutsThem() throws {
        let (editor, _) = editorWithCube()
        let layout = try #require(GizmoLayout(object: editor.selectedObject!, camera: editor.displayedCamera, viewport: viewport))
        func at(_ h: RenderHandle, _ local: SIMD3<Float>) -> SIMD3<Float> {
            let p = h.transform * SIMD4(local, 1)
            return SIMD3(p.x, p.y, p.z)
        }

        editor.mode = .move
        let move = WGPUCanvasScene.handles(editor) { _ in .one }
        #expect(move.map(\.shape) == [.cylinder, .cone, .cylinder, .cone])
        let x = try #require(layout.armSegment(.moveAxis(.x)))
        #expect(simd_distance(at(move[1], [0.5, 0, 0]), SIMD3<Float>(x.end)) < 1e-3, "the cone's tip ends the arm")
        #expect(simd_distance(at(move[0], [-0.5, 0, 0]), SIMD3<Float>(x.start)) < 1e-3, "the shaft starts it")

        editor.mode = .rotate
        let rotate = WGPUCanvasScene.handles(editor) { _ in .one }
        #expect(rotate.map(\.shape) == [.torus, .torus, .torus])
        for (handle, axis) in zip(rotate, [Axis.z, .x, .y]) {
            #expect(simd_distance(at(handle, .zero), SIMD3<Float>(layout.center)) < 1e-3)
            // A point on the ring lies in the plane normal to its axis, at the ring's radius.
            let rim = at(handle, [1, 0, 0]) - SIMD3<Float>(layout.center)
            #expect(abs(simd_length(rim) - Float(layout.ringRadius(axis))) < 1e-2)
            #expect(abs(simd_dot(rim, SIMD3<Float>(axis.unit))) < 1e-2)
        }

        editor.mode = .scale
        let scale = WGPUCanvasScene.handles(editor) { _ in .one }
        #expect(scale.map(\.shape) == [.sphere, .cylinder, .cube, .cylinder, .cube, .cylinder, .cube])
        #expect(simd_distance(at(scale[0], .zero), SIMD3<Float>(layout.uniformHandlePosition)) < 1e-3)

        editor.isPickingFace = true
        #expect(WGPUCanvasScene.handles(editor) { _ in .one }.isEmpty, "no gizmo while picking a face")
    }

    /// Sampo3D's viewport asks the scene what the home view frames and tells it every camera
    /// it shows; the editor picks and sizes the gizmo with that camera. Needs a GPU.
    @Test func rendererFramesTheVolumeAndTellsTheEditorWhatItDraws() {
        let (editor, _) = editorWithCube()
        guard let scene = WGPUCanvasScene(editor: editor) else { return }
        #expect(scene.bounds == editor.homeBounds)
        #expect(scene.homeFocus == editor.homeFocus)
        var turned = editor.displayedCamera
        turned.orbit(yaw: 0.3, pitch: 0)
        scene.draw(from: turned)
        #expect(editor.displayedCamera == turned)
    }

    @Test func liftMovesTrianglesOffTheirSurface() {
        let lifted = WGPUCanvasScene.lift([[0, 0, 0], [1, 0, 0], [0, 1, 0]])
        #expect(lifted.allSatisfy { abs($0.z - 0.15) < 1e-6 })
    }

    /// Draws the selected cube offscreen: the bed, the object in the accent colour, the
    /// background around them. Needs a GPU; passes without one.
    @Test func drawsThePlate() throws {
        let (editor, _) = editorWithCube()
        guard let context = RenderContext.shared, let scene = WGPUCanvasScene(editor: editor, context: context) else { return }
        scene.palette.accent = [1, 0, 0, 1]
        scene.sync(editor)
        let target = try RenderTarget(context: context, width: 800, height: 600)
        try target.draw(scene.scene, frame: WGPUCanvasScene.frame(editor.displayedCamera, size: viewport, extent: editor.homeBounds))
        let image = try target.image()
        if let out = ProcessInfo.processInfo.environment["WGPU_PLATE_IMAGE"],
           let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, "public.png" as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, image, nil)
            CGImageDestinationFinalize(dest)
        }
        var pixels = [UInt8](repeating: 0, count: 800 * 600 * 4)
        let ctx = try #require(CGContext(data: &pixels, width: 800, height: 600, bitsPerComponent: 8, bytesPerRow: 3200,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 800, height: 600))
        func pixel(_ p: CGPoint) -> SIMD3<Int> {
            let i = (Int(p.y) * 800 + Int(p.x)) * 4
            return SIMD3(Int(pixels[i]), Int(pixels[i + 1]), Int(pixels[i + 2]))
        }
        let cube = pixel(editor.displayedCamera.project([117.5, 117.5, 10], in: viewport)!.point)
        #expect(cube.x > cube.y + 60 && cube.x > cube.z + 60, "the selected cube is in the accent colour: \(cube)")
        let corner = pixel(CGPoint(x: 4, y: 4))
        #expect(corner.x < 50 && corner.x == corner.y, "the background is the canvas grey: \(corner)")
    }
}
#endif
