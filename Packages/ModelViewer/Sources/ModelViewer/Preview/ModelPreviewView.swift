// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import RealityKit
import SwiftUI
import UIKit
import simd

/// One model to look at: drag to turn it, pinch to zoom, double-tap to reset. The same
/// flat-shaded mesh, lights and millimetre-to-RealityKit mapping as the plate canvas, without
/// the bed or any editing. Used by the Quick Look preview extension.
public struct ModelPreviewView: View {
    let model: PreviewModel
    @State private var camera: OrbitCamera
    @State private var dragStart: CGSize = .zero
    @State private var zoomStart: Double?
    @State private var scene = PreviewScene()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(model: PreviewModel) {
        self.model = model
        _camera = State(initialValue: Self.home(for: model))
    }

    public var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(scene.anchor)
            await scene.load(model.mesh)
        } update: { _ in
            scene.sync(camera)
        }
        .gesture(orbit.simultaneously(with: zoom))
        .onTapGesture(count: 2) {
            if reduceMotion { camera = Self.home(for: model) } else { withAnimation { camera = Self.home(for: model) } }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("3D model", bundle: .module))
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    private var orbit: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let delta = CGSize(width: value.translation.width - dragStart.width, height: value.translation.height - dragStart.height)
                dragStart = value.translation
                camera.orbit(dx: delta.width, dy: delta.height)
            }
            .onEnded { _ in dragStart = .zero }
    }

    private var zoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = zoomStart ?? camera.distance
                zoomStart = start
                camera.distance = min(max(start / max(value.magnification, 0.01), camera.minDistance), camera.maxDistance)
            }
            .onEnded { _ in zoomStart = nil }
    }

    static func home(for model: PreviewModel) -> OrbitCamera {
        var camera = MeshThumbnail.framing(model.mesh.bounds, yaw: -35 * .pi / 180, pitch: 25 * .pi / 180, margin: 1.25)
        camera.minDistance = max(simd_length(model.mesh.bounds.size) * 0.2, 1)
        camera.maxDistance = camera.distance * 5
        return camera
    }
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
        camera.look(at: CanvasScene.rk(c.target), from: CanvasScene.rk(c.eye), upVector: [0, 1, 0], relativeTo: nil)
    }
}
#endif
