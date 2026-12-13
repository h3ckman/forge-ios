// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import ARKit
import RealityKit
import UIKit

/// Draws ARKit's scene mesh in an `ARView` as `DepthOverlayLines` (docs/plans/create-camera.md,
/// E1): one entity per mesh anchor, rebuilt off the main actor when ARKit updates the anchor,
/// the camera has moved enough to change the distance bands, or the object in focus has
/// changed. The main actor only copies the anchor's geometry and swaps finished meshes in.
@MainActor
final class DepthOverlayRenderer {
    private let root = AnchorEntity(world: .zero)
    private var pieces: [UUID: Piece] = [:]
    private let style: DepthOverlayStyle
    private var materials: [UnlitMaterial]
    private var dotMaterial: UnlitMaterial
    private var lastEye: SIMD3<Float>?
    private var lastObject: ObjectBox?

    /// Rebuild when the camera has moved this far (meters) since a piece was built.
    static let rebuildDistance: Float = 0.15
    /// Pieces whose builds start in one `refresh`, so a big scene doesn't flood the queue.
    static let buildsPerRefresh = 4

    private struct Piece {
        var vertices: [SIMD3<Float>]
        var faces: [SIMD3<UInt32>]
        var entity: Entity
        var builtFrom: SIMD3<Float>?
        var builtFor: ObjectBox?
        var isBuilding = false
        var isStale = true
    }

    var isShown = true {
        didSet { root.isEnabled = isShown }
    }

    init(arView: ARView, style: DepthOverlayStyle = .standard) {
        self.style = style
        materials = style.bands.map { Self.material(opacity: $0.opacity) }
        dotMaterial = Self.material(opacity: style.dotOpacity)
        arView.scene.addAnchor(root)
    }

    private static func material(opacity: Float) -> UnlitMaterial {
        var material = UnlitMaterial(color: .white)
        material.blending = .transparent(opacity: .init(floatLiteral: opacity))
        material.faceCulling = .none
        return material
    }

    // MARK: Anchors

    func update(_ anchors: [ARMeshAnchor]) {
        for anchor in anchors {
            let (vertices, faces) = Self.copy(anchor)
            var piece = pieces[anchor.identifier] ?? Piece(vertices: [], faces: [], entity: Entity())
            if pieces[anchor.identifier] == nil { root.addChild(piece.entity) }
            piece.vertices = vertices
            piece.faces = faces
            piece.isStale = true
            pieces[anchor.identifier] = piece
        }
    }

    func remove(_ anchors: [ARMeshAnchor]) {
        for anchor in anchors {
            pieces.removeValue(forKey: anchor.identifier)?.entity.removeFromParent()
        }
    }

    func removeAll() {
        pieces.values.forEach { $0.entity.removeFromParent() }
        pieces = [:]
    }

    /// The anchor's vertices in the world and its triangles.
    private static func copy(_ anchor: ARMeshAnchor) -> ([SIMD3<Float>], [SIMD3<UInt32>]) {
        let geometry = anchor.geometry
        let source = geometry.vertices
        let transform = anchor.transform
        var vertices = [SIMD3<Float>]()
        vertices.reserveCapacity(source.count)
        let base = source.buffer.contents().advanced(by: source.offset)
        for i in 0..<source.count {
            let p = base.advanced(by: i * source.stride).assumingMemoryBound(to: (Float, Float, Float).self).pointee
            let w = transform * SIMD4(p.0, p.1, p.2, 1)
            vertices.append(SIMD3(w.x, w.y, w.z))
        }
        let element = geometry.faces
        var faces = [SIMD3<UInt32>]()
        guard element.indexCountPerPrimitive == 3 else { return (vertices, faces) }
        faces.reserveCapacity(element.count)
        let indices = element.buffer.contents()
        for f in 0..<element.count {
            func index(_ k: Int) -> UInt32 {
                let at = indices.advanced(by: (f * 3 + k) * element.bytesPerIndex)
                return element.bytesPerIndex == 2 ? UInt32(at.assumingMemoryBound(to: UInt16.self).pointee) : at.assumingMemoryBound(to: UInt32.self).pointee
            }
            faces.append(SIMD3(index(0), index(1), index(2)))
        }
        return (vertices, faces)
    }

    // MARK: Building

    /// Starts the builds that are due: pieces ARKit changed, and all of them once the camera
    /// has moved or the object in focus has changed.
    func refresh(eye: SIMD3<Float>, object: ObjectBox?) {
        let moved = lastEye.map { simd_distance($0, eye) > Self.rebuildDistance } ?? true
        let objectChanged = !Self.same(lastObject, object)
        if moved || objectChanged {
            lastEye = eye
            lastObject = object
            for key in pieces.keys { pieces[key]?.isStale = true }
        }
        let due = pieces.filter { $0.value.isStale && !$0.value.isBuilding }
            .sorted { a, b in Self.distance(a.value, eye) < Self.distance(b.value, eye) }
            .prefix(Self.buildsPerRefresh)
        for (key, piece) in due {
            pieces[key]?.isBuilding = true
            pieces[key]?.isStale = false
            let (vertices, faces, style) = (piece.vertices, piece.faces, style)
            Task { [weak self] in
                let lines = await Task.detached(priority: .utility) {
                    DepthOverlayLines.build(vertices: vertices, faces: faces, eye: eye, object: object, style: style)
                }.value
                self?.finish(key, lines: lines, vertices: vertices, eye: eye)
            }
        }
    }

    private func finish(_ key: UUID, lines: DepthOverlayLines, vertices: [SIMD3<Float>], eye: SIMD3<Float>) {
        guard var piece = pieces[key] else { return }
        piece.isBuilding = false
        piece.builtFrom = eye
        var children: [Entity] = []
        for (band, indices) in lines.bands.enumerated() where !indices.isEmpty {
            if let mesh = try? Self.lineMesh(vertices: vertices, indices: indices) {
                children.append(ModelEntity(mesh: mesh, materials: [materials[band]]))
            }
        }
        if !lines.dots.isEmpty, let mesh = try? Self.dotMesh(lines.dots, facing: eye, size: style.dotSize) {
            children.append(ModelEntity(mesh: mesh, materials: [dotMaterial]))
        }
        piece.entity.children.replaceAll(children)
        pieces[key] = piece
    }

    private static func distance(_ piece: Piece, _ eye: SIMD3<Float>) -> Float {
        guard let first = piece.vertices.first else { return .infinity }
        return simd_distance(first, eye)
    }

    private static func same(_ a: ObjectBox?, _ b: ObjectBox?) -> Bool {
        switch (a, b) {
        case (nil, nil): true
        case let (a?, b?): simd_distance(a.center, b.center) < 0.01 && simd_length(a.size - b.size) < 0.01
        default: false
        }
    }

    /// Lines between pairs of `vertices`.
    private static func lineMesh(vertices: [SIMD3<Float>], indices: [UInt32]) throws -> MeshResource {
        let descriptor = LowLevelMesh.Descriptor(
            vertexCapacity: vertices.count,
            vertexAttributes: [.init(semantic: .position, format: .float3, offset: 0)],
            vertexLayouts: [.init(bufferIndex: 0, bufferStride: MemoryLayout<SIMD3<Float>>.stride)],
            indexCapacity: indices.count, indexType: .uint32
        )
        let mesh = try LowLevelMesh(descriptor: descriptor)
        mesh.withUnsafeMutableBytes(bufferIndex: 0) { target in
            vertices.withUnsafeBytes { target.copyMemory(from: $0) }
        }
        mesh.withUnsafeMutableIndices { target in
            indices.withUnsafeBytes { target.copyMemory(from: $0) }
        }
        let low = vertices.reduce(SIMD3<Float>(repeating: .infinity)) { simd_min($0, $1) }
        let high = vertices.reduce(SIMD3<Float>(repeating: -.infinity)) { simd_max($0, $1) }
        mesh.parts.replaceAll([LowLevelMesh.Part(indexCount: indices.count, topology: .line, bounds: BoundingBox(min: low, max: high))])
        return try MeshResource(from: mesh)
    }

    /// A small triangle at each point, turned to face `eye`.
    private static func dotMesh(_ points: [SIMD3<Float>], facing eye: SIMD3<Float>, size: Float) throws -> MeshResource {
        var positions: [SIMD3<Float>] = []
        positions.reserveCapacity(points.count * 3)
        for p in points {
            let toEye = simd_normalize(eye - p)
            let side = simd_normalize(simd_cross(toEye, abs(toEye.y) > 0.9 ? [1, 0, 0] : [0, 1, 0])) * size
            let up = simd_cross(side, toEye)
            positions += [p + up, p - side * 0.87 - up * 0.5, p + side * 0.87 - up * 0.5]
        }
        var descriptor = MeshDescriptor(name: "dots")
        descriptor.positions = MeshBuffer(positions)
        descriptor.primitives = .triangles(Array(0..<UInt32(positions.count)))
        return try MeshResource.generate(from: [descriptor])
    }
}
#endif
