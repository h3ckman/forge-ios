// SPDX-License-Identifier: AGPL-3.0-only
import ModelViewer
import Sampo3DFormats
import Sampo3DGeometry

extension GeneratorResult {
    /// The parts as plate objects, each centered on its bounds as the plate expects. One part is
    /// named `name` and placed by the plate; several (a box and its lid) are named by the
    /// manifest's outputs and keep where the generator put them, side by side.
    func plateObjects(named name: String, manifest: GeneratorManifest) -> [ImportedObject] {
        let outputs = manifest.value.object?["outputs"]?.array ?? []
        return parts.map { part in
            let (mesh, center) = Self.triangleMesh(part.mesh).centered()
            guard parts.count > 1 else { return ImportedObject(name: name, mesh: mesh) }
            let title = outputs.compactMap(\.object).first { $0["id"]?.string == part.id }?["title"]?.string ?? part.id
            return ImportedObject(name: title, mesh: mesh, placement: center)
        }
    }

    /// Every part as one mesh, where the generator put it: for drawing it.
    var triangleMesh: TriangleMesh { Self.triangleMesh(mesh) }

    private static func triangleMesh(_ mesh: ViewportMesh) -> TriangleMesh {
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        for piece in mesh.parts {
            let offset = UInt32(positions.count)
            positions += piece.positions
            indices += piece.indices.map { $0 + offset }
        }
        return TriangleMesh(positions: positions, indices: indices)
    }

    /// The size of every part together, millimeters along X, Y and Z.
    var size: SIMD3<Float>? {
        let boxes = parts.compactMap(\.stats.bounds)
        guard let first = boxes.first else { return nil }
        let box = boxes.dropFirst().reduce(first) {
            GeneratorStats.Bounds(min: pointwiseMin($0.min, $1.min), max: pointwiseMax($0.max, $1.max))
        }
        return box.size
    }
}
