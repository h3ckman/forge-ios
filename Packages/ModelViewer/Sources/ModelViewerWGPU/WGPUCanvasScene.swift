// SPDX-License-Identifier: AGPL-3.0-only
#if canImport(Sampo3DRender)
import Foundation
import ModelViewer
import Sampo3D
import Sampo3DRender
import simd

/// The plate drawn by Sampo3D's wgpu renderer (forge D-56): bed, objects, gizmo, footprint and
/// lay-flat faces, kept in step with a `PlateEditor`, and the `ViewportRenderer` that Sampo3D's
/// viewport tells where to draw from. Everything is in plate millimeters, Z-up, so no axis
/// change is needed. Picking and the gizmo's hit areas stay with the editor.
@MainActor
final class WGPUCanvasScene: ViewportRenderer {
    /// The canvas's colours, linear RGBA. The canvas is always dark (like desktop slicers).
    struct Palette {
        var accent: SIMD4<Float>
        var red: SIMD4<Float>
        var green: SIMD4<Float>
        var blue: SIMD4<Float>
        var yellow: SIMD4<Float>

        static let background = Palette.linear(white: 0.12)
        static let object = Palette.linear(0.62, 0.68, 0.75)
        static let outside = Palette.linear(0.85, 0.3, 0.25)
        static let outsideSelected = Palette.linear(1, 0.45, 0.35)
        static let white = SIMD4<Float>(1, 1, 1, 1)

        /// Linear RGBA from sRGB components.
        static func linear(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> SIMD4<Float> {
            func l(_ c: Double) -> Float { Float(c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)) }
            return SIMD4(l(r), l(g), l(b), Float(a))
        }

        static func linear(white: Double) -> SIMD4<Float> { linear(white, white, white) }

        /// iOS's dark-appearance system colours, for previews and tests.
        static let standard = Palette(accent: linear(0.04, 0.52, 1), red: linear(1, 0.27, 0.23), green: linear(0.19, 0.82, 0.35),
                                      blue: linear(0.04, 0.52, 1), yellow: linear(1, 0.84, 0.04))
    }

    let scene: RenderScene
    private weak var editor: PlateEditor?
    var palette = Palette.standard
    private var machine: MachineDefinition?
    private var anyOutside: Bool?
    private var meshes: [UUID: RenderScene.MeshID] = [:]
    private var highlightsKey: String?
    private var lastHandles: [RenderHandle] = []

    init?(editor: PlateEditor, context: RenderContext? = .shared) {
        guard let scene = RenderScene(context: context) else { return nil }
        self.scene = scene
        self.editor = editor
    }

    /// The camera for a view of `size` points. The far plane reaches past everything within
    /// `extent` (the build volume, or a model) wherever the camera is; the near one stays a
    /// hundredth of the distance, so depth keeps its precision close up.
    static func frame(_ c: ViewportCamera, size: CGSize, extent: ViewportBounds,
                      background: SIMD4<Float> = Palette.background) -> RenderFrame {
        let aspect = Float(size.width / max(size.height, 1))
        let radius = max(simd_length(extent.size), 100)
        let near = max(c.distance * 0.01, 0.1), far = c.distance + radius * 4
        return RenderFrame(view: c.viewMatrix, projection: c.projectionMatrix(aspectRatio: aspect, near: near, far: far),
                           background: background)
    }

    // MARK: ViewportRenderer

    /// The home view frames the build volume.
    var bounds: ViewportBounds? { editor?.homeBounds }
    var homeFocus: SIMD3<Float>? { editor?.homeFocus }

    /// The viewport shows `camera`: the editor picks with it, the gizmo keeps its size on
    /// screen, and the surface draws on its next frame.
    func draw(from camera: ViewportCamera) {
        guard let editor else { return }
        editor.cameraDidDisplay(camera)
        syncGizmo(editor)
        scene.onChange?()
    }

    // MARK: Sync

    func sync(_ editor: PlateEditor) {
        if machine != editor.plate.machine { buildMachine(editor.plate.machine, outside: anyOutside ?? false) }
        syncObjects(editor)
        syncGizmo(editor)
        syncHighlights(editor)
    }

    private func buildMachine(_ m: MachineDefinition, outside: Bool) {
        machine = m
        var style = RenderBedStyle()
        style.plate = Palette.linear(white: 0.22)
        // RealityKit's minor lines are 0.25 mm bars, mostly thinner than a pixel; a one-pixel
        // line in their colour reads much stronger, so it's closer to the plate.
        style.minorLine = Palette.linear(white: 0.28)
        style.majorLine = Palette.linear(white: 0.5)
        style.volumeEdge = outside ? palette.red : Palette.linear(white: 0.6)
        style.majorEvery = 5
        do {
            try scene.setBed(size: SIMD3<Float>(Float(m.bedSize.x), Float(m.bedSize.y), Float(m.maxHeight)), gridStep: 10, style: style)
        } catch {
            assertionFailure("bed: \(error)")
        }
    }

    private func syncObjects(_ editor: PlateEditor) {
        let plate = editor.plate
        let ids = Set(plate.objects.map(\.id))
        for (id, mesh) in meshes where !ids.contains(id) {
            scene.removeMesh(mesh)
            meshes[id] = nil
        }
        var outside = false
        for object in plate.objects {
            let fits = plate.fit(of: object).fits
            if !fits { outside = true }
            let id: RenderScene.MeshID
            if let existing = meshes[object.id] {
                id = existing
            } else {
                // Flat shaded from the triangles themselves: positions and indices go to the GPU as they are.
                guard let added = try? scene.addMesh(positions: object.mesh.positions, indices: object.mesh.indices) else { continue }
                meshes[object.id] = added
                id = added
            }
            scene.setMesh(id, transform: Self.float4x4(object.transform.matrix),
                          color: color(selected: editor.selection == object.id, fits: fits))
        }
        if outside != anyOutside, let machine {
            anyOutside = outside
            buildMachine(machine, outside: outside)
        }
    }

    private func color(selected: Bool, fits: Bool) -> SIMD4<Float> {
        if !fits { return selected ? Palette.outsideSelected : Palette.outside }
        return selected ? palette.accent : Palette.object
    }

    // MARK: Gizmo

    private func color(for handle: GizmoHandle, active: GizmoHandle?) -> SIMD4<Float> {
        if handle == active { return palette.yellow }
        switch handle {
        case .moveAxis(let a), .ring(let a), .scaleAxis(let a): return [palette.red, palette.green, palette.blue][a.rawValue]
        case .scaleUniform, .body: return Palette.white
        }
    }

    /// The gizmo's handles from the renderer's unit shapes: a move arm is a shaft and a cone, a
    /// scale arm a shaft and a cube, a turn handle a torus.
    static func handles(_ editor: PlateEditor, color: (GizmoHandle) -> SIMD4<Float>) -> [RenderHandle] {
        guard let object = editor.selectedObject, !editor.isPickingFace,
              let layout = GizmoLayout(object: object, camera: editor.displayedCamera, viewport: editor.viewport) else { return [] }
        let r = Float(layout.armLength) * 0.03
        var out: [RenderHandle] = []
        for handle in GizmoLayout.handles(for: editor.mode) {
            let c = color(handle)
            switch handle {
            case .moveAxis, .scaleAxis:
                guard let seg = layout.armSegment(handle) else { continue }
                let s = SIMD3<Float>(seg.start), end = SIMD3<Float>(seg.end)
                let length = simd_length(end - s)
                let dir = simd_normalize(end - s)
                let turn = simd_float4x4(rotation(from: [1, 0, 0], to: dir))
                let isMove = { if case .moveAxis = handle { true } else { false } }()
                let tipLength = isMove ? length * 0.25 : r * 5
                let shaftLength = length - tipLength
                out.append(RenderHandle(.cylinder, transform: translation(s + dir * shaftLength / 2) * turn * scale([shaftLength, 2 * r, 2 * r]), color: c))
                let tipAt = translation(end - dir * tipLength / 2) * turn
                out.append(isMove
                    ? RenderHandle(.cone, transform: tipAt * scale([tipLength, 6.4 * r, 6.4 * r]), color: c)
                    : RenderHandle(.cube, transform: tipAt * scale(SIMD3(repeating: tipLength)), color: c))
            case .ring(let axis):
                let turn = simd_float4x4(rotation(from: [0, 0, 1], to: SIMD3<Float>(axis.unit)))
                out.append(RenderHandle(.torus, transform: translation(SIMD3<Float>(layout.center)) * turn
                    * scale(SIMD3(repeating: Float(layout.ringRadius(axis)))), color: c))
            case .scaleUniform:
                out.append(RenderHandle(.sphere, transform: translation(SIMD3<Float>(layout.uniformHandlePosition)) * scale(SIMD3(repeating: r * 6)), color: c))
            case .body:
                break
            }
        }
        return out
    }

    private func syncGizmo(_ editor: PlateEditor) {
        let handles = Self.handles(editor) { color(for: $0, active: editor.activeHandle) }
        guard handles != lastHandles else { return }
        lastHandles = handles
        scene.setHandles(handles)
    }

    // MARK: Footprint and faces

    private func syncHighlights(_ editor: PlateEditor) {
        var list: [RenderHighlight] = []
        var key = ""
        if let object = editor.selectedObject {
            let fits = editor.plate.fit(of: object).fits
            if editor.isDragging || !fits {
                let b = object.worldBounds
                let lo = SIMD2<Float>(Float(b.min.x), Float(b.min.y)), hi = SIMD2<Float>(Float(b.max.x), Float(b.max.y))
                let z: Float = 0.25
                let corners: [SIMD3<Float>] = [[lo.x, lo.y, z], [hi.x, lo.y, z], [hi.x, hi.y, z], [lo.x, lo.y, z], [hi.x, hi.y, z], [lo.x, hi.y, z]]
                var c = fits ? palette.green : palette.red
                c.w = 0.35
                list.append(RenderHighlight(corners: corners, color: c))
                key += "foot|\(corners)|\(fits)"
            }
            if editor.isPickingFace {
                let t = object.transform
                let preview = editor.layFlatPreview
                key += "|faces|\(object.id)|\(t.position)|\(t.rotation.vector)|\(t.scale)|\(preview.map { "\($0.normal)|\($0.point)" } ?? "-")"
                if key != highlightsKey {
                    let candidates = FaceRegion.restingFaces(of: object).flatMap { $0 }
                    list.append(RenderHighlight(corners: Self.lift(candidates), color: [1, 1, 1, 0.35]))
                    if let preview {
                        var tint = palette.accent
                        tint.w = 0.7
                        list.append(RenderHighlight(corners: Self.lift(Self.lift(FaceRegion.triangles(of: object, hit: preview))), color: tint))
                    }
                }
            }
        }
        guard key != highlightsKey else { return }
        highlightsKey = key
        try? scene.setHighlights(list)
    }

    /// Triangles moved 0.15 mm off their surface, so they don't fight it for depth.
    static func lift(_ corners: [SIMD3<Float>]) -> [SIMD3<Float>] {
        var out = corners
        var i = 0
        while i + 2 < out.count {
            let c = simd_cross(out[i + 1] - out[i], out[i + 2] - out[i])
            if simd_length(c) > 0 {
                let n = simd_normalize(c)
                for k in 0..<3 { out[i + k] += n * 0.15 }
            }
            i += 3
        }
        return out
    }

    static func float4x4(_ m: simd_double4x4) -> simd_float4x4 {
        simd_float4x4(SIMD4<Float>(m.columns.0), SIMD4<Float>(m.columns.1), SIMD4<Float>(m.columns.2), SIMD4<Float>(m.columns.3))
    }
}

private func translation(_ t: SIMD3<Float>) -> simd_float4x4 {
    var m = matrix_identity_float4x4
    m.columns.3 = SIMD4(t, 1)
    return m
}

private func scale(_ s: SIMD3<Float>) -> simd_float4x4 { simd_float4x4(diagonal: SIMD4(s, 1)) }

/// The shortest turn taking unit vector `a` to unit vector `b`.
private func rotation(from a: SIMD3<Float>, to b: SIMD3<Float>) -> simd_quatf {
    let d = simd_dot(a, b)
    if d < -0.9999 {
        let axis = simd_normalize(simd_cross(a, abs(a.x) < 0.9 ? [1, 0, 0] : [0, 1, 0]))
        return simd_quatf(angle: .pi, axis: axis)
    }
    return simd_quatf(from: a, to: b)
}
#endif
