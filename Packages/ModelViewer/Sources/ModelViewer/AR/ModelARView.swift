// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import ARKit
import RealityKit
import SwiftUI
import UIKit
import simd

/// A model life size in the room: RealityKit finds a horizontal surface, the model stands on
/// it at 1:1 (`ARPlacement`), and a readout gives its size. Drag sideways to turn it.
/// Without world tracking (the simulator, older devices) it says so instead.
public struct ModelARView: View {
    let mesh: TriangleMesh
    let name: String
    @State private var placed = ModelEntity()
    @State private var yaw: Float = 0
    @State private var dragStart: CGFloat = 0
    @Environment(\.dismiss) private var dismiss

    /// `mesh` in mm, Z-up: a plate object or a reduced `PreviewModel` mesh.
    public init(mesh: TriangleMesh, name: String) {
        self.mesh = mesh
        self.name = name
    }

    public static var isSupported: Bool { ARWorldTrackingConfiguration.isSupported }

    public var body: some View {
        ZStack {
            if Self.isSupported {
                scene
            } else {
                ContentUnavailableView {
                    Label { Text("AR isn't available here", bundle: .module) } icon: { Image(systemName: "arkit") }
                } description: {
                    Text("Viewing a model life size needs an iPhone or iPad camera with world tracking.", bundle: .module)
                }
            }
        }
        .overlay(alignment: .top) { readout }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Label { Text("Done", bundle: .module) } icon: { Image(systemName: "xmark") }
                    .labelStyle(.iconOnly)
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .padding()
        }
    }

    private var scene: some View {
        RealityView { content in
            content.camera = .spatialTracking
            let anchor = AnchorEntity(.plane(.horizontal, classification: .any, minimumBounds: [0.08, 0.08]))
            let holder = Entity()
            holder.name = "turntable"
            anchor.addChild(holder)
            holder.addChild(placed)
            placed.transform = Transform(matrix: ARPlacement.transform(for: mesh.bounds))
            content.add(anchor)
            let mesh = self.mesh
            let resource = try? await Task.detached(priority: .userInitiated) {
                try await MeshResource(from: [MeshBuilding.flatShaded(mesh)])
            }.value
            if let resource {
                placed.model = ModelComponent(mesh: resource, materials: [
                    SimpleMaterial(color: UIColor(red: 0.62, green: 0.68, blue: 0.75, alpha: 1), roughness: 0.55, isMetallic: false),
                ])
                placed.components.set(GroundingShadowComponent(castsShadow: true))
            }
        } update: { _ in
            placed.parent?.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
        }
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    // The canvas's orbit rate, so turning feels the same in every 3D view.
                    yaw += Float(Double(value.translation.width - dragStart) * OrbitCamera.orbitDegreesPerPoint * .pi / 180)
                    dragStart = value.translation.width
                }
                .onEnded { _ in dragStart = 0 }
        )
        .ignoresSafeArea()
        .accessibilityLabel(Text("\(name), life size in the camera view", bundle: .module))
    }

    private var readout: some View {
        let size = ARPlacement.readout(for: mesh.bounds)
        return VStack(spacing: 2) {
            Text(name).font(.headline)
            Text(Self.sizeText(size)).font(.callout.monospacedDigit())
            Text("Life size · Point at a table or the floor", bundle: .module)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(in: .rect(cornerRadius: 16))
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
    }

    /// "42.0 × 30.5 × 12.0 mm" (width × depth × height).
    public static func sizeText(_ size: SIMD3<Double>) -> String {
        let f = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
        return String(localized: "\(size.x.formatted(f)) × \(size.y.formatted(f)) × \(size.z.formatted(f)) mm", bundle: .module)
    }
}
#endif
