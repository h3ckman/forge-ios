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
    private enum Phase {
        case preparing
        case ready(WGPUModelScene)
        case failed(WGPUModelScene.Failure)
    }

    let model: PreviewModel
    let background: Color
    @State private var camera: ViewportCamera?
    @State private var phase = Phase.preparing
    @State private var attempt = 0

    /// - Parameters:
    ///   - model: What to show, read and reduced already (off the main actor).
    ///   - background: Behind the model, from edge to edge.
    public init(model: PreviewModel, background: Color) {
        self.model = model
        self.background = background
    }

    public var body: some View {
        ZStack {
            background
            switch phase {
            case .preparing:
                ProgressView()
            case .ready(let scene):
                let background = WGPUCanvasScene.Palette.linear(background)
                ViewportView(camera: $camera, renderer: scene) { _ in
                    RenderSurface(scene: scene.scene) { size in scene.frame(size: size, background: background) }
                }
                .viewportAccessibilityLabel(Text("3D model", bundle: .module))
            case .failed(.noGPU):
                ContentUnavailableView {
                    Label { Text("The wgpu renderer has no GPU", bundle: .module) } icon: { Image(systemName: "cube.transparent") }
                }
            case .failed(.upload):
                ContentUnavailableView {
                    Label {
                        Text("Couldn't Show the Model", bundle: .module)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                } description: {
                    Text("The 3D renderer couldn't take this model.", bundle: .module)
                } actions: {
                    Button { attempt += 1 } label: { Text("Try Again", bundle: .module) }
                }
            }
        }
        // After the first frame rather than in `body`, so the view shows while the mesh goes to
        // the GPU. The copy runs off the main actor; only adding it to the scene runs here.
        .task(id: ModelKey(mesh: ObjectIdentifier(model.mesh), attempt: attempt)) {
            phase = .preparing
            do throws(WGPUModelScene.Failure) {
                let prepared = try await WGPUModelScene.prepare(model.mesh)
                phase = .ready(try WGPUModelScene(mesh: prepared, bounds: model.mesh.isEmpty ? nil : model.mesh.bounds.viewportBounds))
            } catch {
                phase = .failed(error)
            }
        }
    }

    private struct ModelKey: Hashable {
        let mesh: ObjectIdentifier
        let attempt: Int
    }
}

/// One mesh in the wgpu renderer, in the plate's object color, and the `ViewportRenderer`
/// that Sampo3D's viewport tells where to draw from.
@MainActor
final class WGPUModelScene: ViewportRenderer {
    enum Failure: Error {
        /// No GPU the renderer can use.
        case noGPU
        /// The renderer refused the mesh.
        case upload(RenderError)
    }

    let scene: RenderScene
    let bounds: ViewportBounds?
    /// The camera the viewport last showed; nil until it first draws.
    private(set) var displayed: ViewportCamera?

    /// Copies `mesh` to the GPU off the main actor (SWIFT-3), flat shaded from the triangles
    /// themselves, as the plate draws its objects.
    @concurrent
    nonisolated static func prepare(_ mesh: TriangleMesh, context: RenderContext? = .shared) async throws(Failure) -> RenderMesh {
        guard let context else { throw .noGPU }
        do {
            return try RenderMesh(context: context, positions: mesh.positions, indices: mesh.indices)
        } catch let error as RenderError {
            throw .upload(error)
        } catch {
            preconditionFailure("RenderMesh throws only RenderError: \(error)")
        }
    }

    /// A scene of one mesh already on the GPU (`prepare`), framed by `bounds`.
    init(mesh: RenderMesh, bounds: ViewportBounds?) throws(Failure) {
        guard let scene = RenderScene(context: mesh.context) else { throw .noGPU }
        self.scene = scene
        self.bounds = bounds
        do {
            let id = try scene.addMesh(mesh)
            scene.setMesh(id, transform: matrix_identity_float4x4, color: WGPUCanvasScene.Palette.object)
        } catch let error as RenderError {
            throw .upload(error)
        } catch {
            preconditionFailure("RenderScene.addMesh throws only RenderError: \(error)")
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
