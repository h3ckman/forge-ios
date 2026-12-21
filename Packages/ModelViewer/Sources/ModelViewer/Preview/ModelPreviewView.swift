// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import RealityKit
import SwiftUI
import UIKit
import simd

/// One model to look at, with the plate canvas's camera and gestures (`OrbitCamera`,
/// `OrbitInput`): one finger or the pointer orbits, two fingers pan, pinch or the wheel zooms,
/// double-tap goes home. The same flat-shaded mesh, lights and millimetre-to-RealityKit
/// mapping as the canvas, without the bed or any editing. Used by the Quick Look preview.
public struct ModelPreviewView: View {
    let model: PreviewModel
    @State private var camera: PreviewCamera
    @State private var scene = PreviewScene()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(model: PreviewModel) {
        self.model = model
        _camera = State(initialValue: PreviewCamera(bounds: model.mesh.bounds))
    }

    public var body: some View {
        ZStack {
            RealityView { content in
                content.camera = .virtual
                content.add(scene.anchor)
                await scene.load(model.mesh)
            } update: { _ in
                scene.sync(camera.camera)
            }
            .accessibilityHidden(true)
            OrbitInput(target: camera) { camera.goHome(animated: !reduceMotion) }
                .accessibilityHidden(true)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { camera.viewport = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("3D model", bundle: .module))
        .accessibilityAddTraits(.allowsDirectInteraction)
    }
}

/// A camera around one model: the canvas's home view (`OrbitCamera.home`) taken around the
/// model's bounds instead of a build volume, re-framed when the view's size changes until
/// the person moves it.
@MainActor @Observable
final class PreviewCamera: CameraControlling {
    private(set) var camera: OrbitCamera
    private let bounds: Box3
    private var isHome = true
    var viewport: CGSize = CGSize(width: 1, height: 1) {
        didSet { if viewport != oldValue, isHome { camera = home } }
    }

    init(bounds: Box3) {
        self.bounds = bounds
        camera = OrbitCamera.home(volumeMin: bounds.min, volumeMax: bounds.max)
        camera = home
    }

    var home: OrbitCamera {
        let aspect = Double(viewport.width / max(viewport.height, 1))
        var home = OrbitCamera.home(volumeMin: bounds.min, volumeMax: bounds.max, aspect: aspect)
        // Around a model rather than a volume: aim at its middle, and let it be zoomed close.
        home.target = bounds.center
        home.minDistance = max(simd_length(bounds.size) * 0.2, 1)
        return home
    }

    func goHome(animated: Bool) {
        let target = home
        guard animated else { camera = target; isHome = true; return }
        CameraAnimation.run(from: camera, to: target, apply: { [weak self] in self?.camera = $0 },
                            done: { [weak self] in self?.isHome = true })
    }

    func orbit(dx: Double, dy: Double) { isHome = false; camera.orbit(dx: dx, dy: dy) }
    func pan(dx: Double, dy: Double) { isHome = false; camera.pan(dx: dx, dy: dy, viewportHeight: Double(viewport.height)) }
    func zoom(by factor: Double) { isHome = false; camera.zoom(by: factor) }
}

@MainActor
final class PreviewScene {
    let anchor = Entity()
    private let root = Entity()
    private let camera = PerspectiveCamera()
    private let object = ModelEntity()

    init() {
        root.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        root.scale = SIMD3(repeating: 0.001)
        anchor.addChild(root)
        anchor.addChild(camera)
        root.addChild(object)
        let key = DirectionalLight()
        key.light.intensity = 2600
        key.look(at: .zero, from: [0.3, 1, 0.6], relativeTo: nil)
        anchor.addChild(key)
        let fill = DirectionalLight()
        fill.light.intensity = 900
        fill.look(at: .zero, from: [-0.6, 0.2, -0.4], relativeTo: nil)
        anchor.addChild(fill)
    }

    func load(_ mesh: TriangleMesh) async {
        let resource = try? await Task.detached(priority: .userInitiated) {
            try await MeshResource(from: [MeshBuilding.flatShaded(mesh)])
        }.value
        guard let resource else { return }
        object.model = ModelComponent(mesh: resource, materials: [
            SimpleMaterial(color: UIColor(red: 0.62, green: 0.68, blue: 0.75, alpha: 1), roughness: 0.55, isMetallic: false),
        ])
    }

    func sync(_ c: OrbitCamera) {
        camera.camera.fieldOfViewInDegrees = Float(c.verticalFOV * 180 / .pi)
        camera.camera.near = Float(max(c.distance * 0.01, 0.1) * 0.001)
        camera.camera.far = Float(c.maxDistance * 4 * 0.001)
        camera.look(at: Self.realityKit(c.target), from: Self.realityKit(c.eye), upVector: [0, 1, 0], relativeTo: nil)
    }

    /// Plate mm, Z-up → RealityKit meters, Y-up (the same map `root` applies).
    static func realityKit(_ p: SIMD3<Double>) -> SIMD3<Float> {
        SIMD3(Float(p.x), Float(p.z), Float(-p.y)) * 0.001
    }
}
#endif
