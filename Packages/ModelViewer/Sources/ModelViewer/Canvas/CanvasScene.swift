// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import Foundation
import RealityKit
import UIKit
import simd

/// The RealityKit entities behind a `PlateCanvas`, kept in step with a `PlateEditor`.
/// Everything under `root` is in printer millimeters, Z-up (D-15); `root` turns that into
/// RealityKit's meters, Y-up. The G-code preview uses the same root and camera
/// (forge-ios docs/features/workspace.md, "Camera").
@MainActor
final class CanvasScene {
    let anchor = Entity()
    let root = Entity()
    let camera = PerspectiveCamera()

    private let bed = ModelEntity()
    private let gridMinor = ModelEntity()
    private let gridMajor = ModelEntity()
    private let volume = ModelEntity()
    private let footprint = ModelEntity()
    private let faceCandidates = ModelEntity()
    private let facePreview = ModelEntity()
    private let gizmo = Entity()
    private var handles: [GizmoHandle: Entity] = [:]
    private var objects: [UUID: ModelEntity] = [:]
    private var objectMaterialKey: [UUID: Int] = [:]
    private var meshes: [ObjectIdentifier: MeshResource] = [:]
    private var loading: Set<ObjectIdentifier> = []
    private var machine: MachineDefinition?
    private var anyOutside: Bool?
    private var faceKey: String?
    private var accent = UIColor.tintColor
    /// Called with true while any object's mesh is still being built, false once all are in.
    var onLoadingChange: (@MainActor (Bool) -> Void)?

    init() {
        root.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        root.scale = SIMD3(repeating: 0.001)
        anchor.addChild(root)
        anchor.addChild(camera)

        let key = DirectionalLight()
        key.light.intensity = 2600
        key.look(at: .zero, from: [0.3, 1, 0.6], relativeTo: nil)
        anchor.addChild(key)
        let fill = DirectionalLight()
        fill.light.intensity = 900
        fill.look(at: .zero, from: [-0.6, 0.2, -0.4], relativeTo: nil)
        anchor.addChild(fill)

        for e in [bed, gridMinor, gridMajor, volume, footprint, faceCandidates, facePreview] { root.addChild(e) }
        root.addChild(gizmo)
        buildGizmo()
    }

    // MARK: Sync

    func sync(_ editor: PlateEditor, accent: UIColor) {
        if accent != self.accent { self.accent = accent; objectMaterialKey.removeAll() }
        if machine != editor.plate.machine { buildMachine(editor.plate.machine) }
        syncCamera(editor.camera)
        syncObjects(editor)
        syncGizmo(editor)
        syncFootprint(editor)
        syncFaces(editor)
    }

    /// What a camera step changes: the camera, and the gizmo (sized in screen points).
    func syncView(_ editor: PlateEditor) {
        syncCamera(editor.camera)
        syncGizmo(editor)
    }

    private func syncCamera(_ c: OrbitCamera) {
        camera.camera.fieldOfViewInDegrees = Float(c.verticalFOV * 180 / .pi)
        camera.camera.near = Float(c.near * 0.001)
        camera.camera.far = Float(c.far * 0.001)
        camera.look(at: Self.rk(c.target), from: Self.rk(c.eye), upVector: [0, 1, 0], relativeTo: nil)
    }

    /// Plate mm, Z-up → RealityKit meters, Y-up (the same map `root` applies).
    static func rk(_ p: SIMD3<Double>) -> SIMD3<Float> {
        SIMD3(Float(p.x), Float(p.z), Float(-p.y)) * 0.001
    }

    private func buildMachine(_ m: MachineDefinition) {
        machine = m
        let size = SIMD3<Float>(Float(m.bedSize.x), Float(m.bedSize.y), 2)
        bed.model = ModelComponent(mesh: .generateBox(size: size, cornerRadius: 1),
                                   materials: [SimpleMaterial(color: UIColor(white: 0.22, alpha: 1), roughness: 0.8, isMetallic: false)])
        bed.position = [Float(m.bedSize.x) / 2, Float(m.bedSize.y) / 2, -1]
        let grid = MeshBuilding.grid(bed: m.bedSize)
        gridMinor.model = (try? MeshResource.generate(from: [grid.minor])).map {
            ModelComponent(mesh: $0, materials: [UnlitMaterial(color: UIColor(white: 0.36, alpha: 1))])
        }
        gridMajor.model = (try? MeshResource.generate(from: [grid.major])).map {
            ModelComponent(mesh: $0, materials: [UnlitMaterial(color: UIColor(white: 0.5, alpha: 1))])
        }
        let edges = MeshBuilding.bars(MeshBuilding.boxEdges(m.volume), width: 0.8, name: "volume")
        volume.model = (try? MeshResource.generate(from: [edges])).map {
            ModelComponent(mesh: $0, materials: [UnlitMaterial(color: Self.volumeColor)])
        }
        anyOutside = nil
    }

    private func syncObjects(_ editor: PlateEditor) {
        let plate = editor.plate
        let ids = Set(plate.objects.map(\.id))
        for (id, e) in objects where !ids.contains(id) {
            e.removeFromParent()
            objects[id] = nil
            objectMaterialKey[id] = nil
        }
        var outside = false
        for object in plate.objects {
            let e = objects[object.id] ?? {
                let e = ModelEntity()
                e.name = object.name
                root.addChild(e)
                objects[object.id] = e
                return e
            }()
            e.transform = Transform(matrix: Self.float4x4(object.transform.matrix))
            let fits = plate.fit(of: object).fits
            if !fits { outside = true }
            let selected = editor.selection == object.id
            let key = (selected ? 1 : 0) | (fits ? 0 : 2)
            let meshID = ObjectIdentifier(object.mesh)
            if let resource = meshes[meshID] {
                if e.model == nil || objectMaterialKey[object.id] != key {
                    e.model = ModelComponent(mesh: resource, materials: [material(selected: selected, fits: fits)])
                    objectMaterialKey[object.id] = key
                }
            } else {
                load(object.mesh, then: { [weak self, weak editor] in
                    guard let self, let editor else { return }
                    self.objectMaterialKey.removeAll()
                    self.sync(editor, accent: self.accent)
                })
            }
        }
        if outside != anyOutside {
            anyOutside = outside
            volume.model?.materials = [UnlitMaterial(color: outside ? .systemRed : Self.volumeColor)]
        }
    }

    private func load(_ mesh: TriangleMesh, then done: @escaping @MainActor () -> Void) {
        let id = ObjectIdentifier(mesh)
        guard !loading.contains(id) else { return }
        loading.insert(id)
        Task {
            // Reported from the task, not from inside the RealityView update that started it.
            onLoadingChange?(true)
            // Building the descriptor and the resource happens off the main actor (big meshes).
            let resource = try? await Task.detached(priority: .userInitiated) {
                try await MeshResource(from: [MeshBuilding.flatShaded(mesh)])
            }.value
            if let resource { meshes[id] = resource }
            loading.remove(id)
            if loading.isEmpty { onLoadingChange?(false) }
            done()
        }
    }

    private func material(selected: Bool, fits: Bool) -> RealityKit.Material {
        var base = UIColor(red: 0.62, green: 0.68, blue: 0.75, alpha: 1)
        if selected { base = accent }
        if !fits { base = selected ? UIColor(red: 1, green: 0.45, blue: 0.35, alpha: 1) : UIColor(red: 0.85, green: 0.3, blue: 0.25, alpha: 1) }
        return SimpleMaterial(color: base, roughness: 0.55, isMetallic: false)
    }

    // MARK: Gizmo

    private func buildGizmo() {
        let shaft = MeshResource.generateCylinder(height: 1, radius: 1)
        let cone = MeshResource.generateCone(height: 1, radius: 1)
        let cube = MeshResource.generateBox(size: 1)
        let ring = (try? MeshResource.generate(from: [MeshBuilding.torus()])) ?? .generateSphere(radius: 1)
        let knob = MeshResource.generateSphere(radius: 1)

        func arm(tip: MeshResource) -> Entity {
            let e = Entity()
            let s = ModelEntity(mesh: shaft, materials: [])
            s.name = "shaft"
            let t = ModelEntity(mesh: tip, materials: [])
            t.name = "tip"
            e.addChild(s)
            e.addChild(t)
            return e
        }
        for a in [Axis.x, .y] { handles[.moveAxis(a)] = arm(tip: cone) }
        for a in Axis.allCases {
            handles[.scaleAxis(a)] = arm(tip: cube)
            handles[.ring(a)] = ModelEntity(mesh: ring, materials: [])
        }
        handles[.scaleUniform] = ModelEntity(mesh: knob, materials: [])
        for (_, e) in handles { gizmo.addChild(e) }
    }

    private func color(for handle: GizmoHandle, active: GizmoHandle?) -> UIColor {
        if handle == active { return .systemYellow }
        switch handle {
        case .moveAxis(let a), .ring(let a), .scaleAxis(let a): return [.systemRed, .systemGreen, .systemBlue][a.rawValue]
        case .scaleUniform, .body: return .white
        }
    }

    private func syncGizmo(_ editor: PlateEditor) {
        guard let object = editor.selectedObject, !editor.isPickingFace,
              let layout = GizmoLayout(object: object, camera: editor.camera, viewport: editor.viewport) else {
            gizmo.isEnabled = false
            return
        }
        gizmo.isEnabled = true
        let visible = Set(GizmoLayout.handles(for: editor.mode))
        let r = Float(layout.armLength) * 0.03
        for (handle, e) in handles {
            e.isEnabled = visible.contains(handle)
            guard e.isEnabled else { continue }
            let mat = UnlitMaterial(color: color(for: handle, active: editor.activeHandle))
            switch handle {
            case .moveAxis, .scaleAxis:
                guard let seg = layout.armSegment(handle) else { continue }
                let s = SIMD3<Float>(seg.start), end = SIMD3<Float>(seg.end)
                let length = simd_length(end - s)
                let dir = simd_normalize(end - s)
                let q = Self.quatf(Plate.rotation(from: [0, 1, 0], to: SIMD3<Double>(dir)))
                let isMove = { if case .moveAxis = handle { true } else { false } }()
                let tipLength = isMove ? length * 0.25 : r * 5
                let shaft = e.findEntity(named: "shaft") as? ModelEntity
                let tip = e.findEntity(named: "tip") as? ModelEntity
                shaft?.transform = Transform(scale: [r, length - tipLength, r], rotation: q, translation: s + dir * (length - tipLength) / 2)
                tip?.transform = Transform(scale: isMove ? [r * 3.2, tipLength, r * 3.2] : SIMD3(repeating: tipLength),
                                           rotation: q, translation: end - dir * tipLength / 2)
                shaft?.model?.materials = [mat]
                tip?.model?.materials = [mat]
            case .ring(let axis):
                let q = Self.quatf(Plate.rotation(from: [0, 0, 1], to: axis.unit))
                e.transform = Transform(scale: SIMD3(repeating: Float(layout.ringRadius(axis))), rotation: q, translation: SIMD3<Float>(layout.center))
                (e as? ModelEntity)?.model?.materials = [mat]
            case .scaleUniform:
                e.transform = Transform(scale: SIMD3(repeating: r * 3), rotation: simd_quatf(), translation: SIMD3<Float>(layout.uniformHandlePosition))
                (e as? ModelEntity)?.model?.materials = [mat]
            case .body:
                break
            }
        }
    }

    // MARK: Footprint and faces

    private func syncFootprint(_ editor: PlateEditor) {
        guard let object = editor.selectedObject else { footprint.isEnabled = false; return }
        let fits = editor.plate.fit(of: object).fits
        guard editor.isDragging || !fits else { footprint.isEnabled = false; return }
        let b = object.worldBounds
        footprint.isEnabled = true
        if footprint.model == nil {
            footprint.model = ModelComponent(mesh: .generateBox(size: 1), materials: [])
        }
        var m = UnlitMaterial(color: fits ? .systemGreen : .systemRed)
        m.blending = .transparent(opacity: 0.35)
        footprint.model?.materials = [m]
        footprint.transform = Transform(scale: [Float(b.size.x), Float(b.size.y), 0.2], rotation: simd_quatf(),
                                        translation: [Float(b.center.x), Float(b.center.y), 0.15])
    }

    private func syncFaces(_ editor: PlateEditor) {
        guard editor.isPickingFace, let object = editor.selectedObject else {
            faceCandidates.isEnabled = false
            facePreview.isEnabled = false
            faceKey = nil
            return
        }
        let t = object.transform
        let preview = editor.layFlatPreview
        let key = "\(object.id)|\(t.position)|\(t.rotation.vector)|\(t.scale)|\(preview.map { "\($0.normal)|\($0.point)" } ?? "-")"
        faceCandidates.isEnabled = true
        guard key != faceKey else { return }
        faceKey = key

        let lift = { (corners: [SIMD3<Float>]) -> [SIMD3<Float>] in
            var out = corners
            var i = 0
            while i + 2 < out.count {
                let n = simd_normalize(simd_cross(out[i + 1] - out[i], out[i + 2] - out[i]))
                for k in 0..<3 { out[i + k] += n * 0.15 }
                i += 3
            }
            return out
        }
        let candidates = FaceRegion.restingFaces(of: object).flatMap { $0 }
        var white = UnlitMaterial(color: .white)
        white.blending = .transparent(opacity: 0.35)
        faceCandidates.model = candidates.isEmpty ? nil : (try? MeshResource.generate(from: [MeshBuilding.flatShaded(corners: lift(candidates), name: "faces")]))
            .map { ModelComponent(mesh: $0, materials: [white]) }

        if let preview {
            let corners = FaceRegion.triangles(of: object, hit: preview)
            var tint = UnlitMaterial(color: accent)
            tint.blending = .transparent(opacity: 0.7)
            facePreview.model = corners.isEmpty ? nil : (try? MeshResource.generate(from: [MeshBuilding.flatShaded(corners: lift(lift(corners)), name: "face")]))
                .map { ModelComponent(mesh: $0, materials: [tint]) }
            facePreview.isEnabled = true
        } else {
            facePreview.isEnabled = false
        }
    }

    /// The canvas is always dark (like desktop slicers), so its colors are fixed, not dynamic.
    static let volumeColor = UIColor(white: 0.6, alpha: 1)

    static func quatf(_ q: simd_quatd) -> simd_quatf {
        simd_quatf(ix: Float(q.imag.x), iy: Float(q.imag.y), iz: Float(q.imag.z), r: Float(q.real))
    }

    static func float4x4(_ m: simd_double4x4) -> simd_float4x4 {
        simd_float4x4(SIMD4<Float>(m.columns.0), SIMD4<Float>(m.columns.1), SIMD4<Float>(m.columns.2), SIMD4<Float>(m.columns.3))
    }
}
#endif
