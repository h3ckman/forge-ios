// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS) && canImport(Sampo3DRender)
import ModelViewer
import Sampo3D
import Sampo3DRender
import SwiftUI
import simd

/// One model to turn and zoom: View in 3D and the Quick Look preview. Sampo3D's `ViewportView`
/// moves the camera with the plate's gestures (forge D-52), and its wgpu renderer draws the
/// model the way the plate draws its objects (forge D-56), without the bed or any editing. The
/// home view frames the model.
public struct ModelView: View {
    let model: PreviewModel
    let background: Color
    @State private var camera: ViewportCamera?
    @State private var holder = ModelSceneHolder()

    /// - Parameters:
    ///   - model: What to show.
    ///   - background: Behind the model, from edge to edge.
    public init(model: PreviewModel, background: Color) {
        self.model = model
        self.background = background
    }

    public var body: some View {
        if let scene = holder.scene(for: model.mesh) {
            let background = WGPUCanvasScene.Palette.linear(background)
            ViewportView(camera: $camera, renderer: scene) { _ in
                RenderSurface(scene: scene.scene) { size in scene.frame(size: size, background: background) }
            }
            .viewportAccessibilityLabel(Text("3D model", bundle: .module))
        } else {
            ContentUnavailableView {
                Label { Text("The wgpu renderer has no GPU", bundle: .module) } icon: { Image(systemName: "cube.transparent") }
            }
        }
    }
}

/// Makes the scene once per mesh, when the view first draws (a `@State` initial value is
/// evaluated every time the view is recreated).
@MainActor
private final class ModelSceneHolder {
    /// The mesh the scene was made for, held weakly so a new model never gets an old one's scene.
    private weak var mesh: TriangleMesh?
    private var scene: WGPUModelScene?

    func scene(for mesh: TriangleMesh) -> WGPUModelScene? {
        if self.mesh === mesh { return scene }
        self.mesh = mesh
        scene = WGPUModelScene(mesh: mesh)
        return scene
    }
}

/// One mesh in the wgpu renderer, in the plate's object color, and the `ViewportRenderer`
/// that Sampo3D's viewport tells where to draw from.
@MainActor
final class WGPUModelScene: ViewportRenderer {
    let scene: RenderScene
    let bounds: ViewportBounds?
    /// The camera the viewport last showed; nil until it first draws.
    private(set) var displayed: ViewportCamera?

    /// Nil when there's no GPU the renderer can use.
    init?(mesh: TriangleMesh, context: RenderContext? = .shared) {
        guard let scene = RenderScene(context: context) else { return nil }
        self.scene = scene
        bounds = mesh.isEmpty ? nil : mesh.bounds.viewportBounds
        do {
            // Flat shaded from the triangles themselves, as the plate draws its objects.
            let id = try scene.addMesh(positions: mesh.positions, indices: mesh.indices)
            scene.setMesh(id, transform: matrix_identity_float4x4, color: WGPUCanvasScene.Palette.object)
        } catch {
            assertionFailure("model: \(error)")
        }
    }

    func draw(from camera: ViewportCamera) {
        displayed = camera
        scene.onChange?()
    }

    /// The frame for a view of `size` points, from the camera the viewport last showed.
    func frame(size: CGSize, background: SIMD4<Float>) -> RenderFrame? {
        guard let displayed, let bounds else { return nil }
        return WGPUCanvasScene.frame(displayed, size: size, extent: bounds, background: background)
    }
}
#endif
