// SPDX-License-Identifier: MPL-2.0
import Foundation
@testable import MeshKit

/// Fixture meshes built in code, so the tests run anywhere (Linux included) with no files.
enum Fixtures {
    /// A box from `min` to `max`, outward faces, eight shared corners.
    static func box(_ min: Vec3 = .zero, _ max: Vec3 = Vec3(10, 10, 10)) -> Mesh {
        let p = [
            Vec3(min.x, min.y, min.z), Vec3(max.x, min.y, min.z), Vec3(max.x, max.y, min.z), Vec3(min.x, max.y, min.z),
            Vec3(min.x, min.y, max.z), Vec3(max.x, min.y, max.z), Vec3(max.x, max.y, max.z), Vec3(min.x, max.y, max.z),
        ]
        let f = [
            Face(0, 2, 1), Face(0, 3, 2),  // bottom
            Face(4, 5, 6), Face(4, 6, 7),  // top
            Face(0, 1, 5), Face(0, 5, 4),  // front
            Face(1, 2, 6), Face(1, 6, 5),  // right
            Face(2, 3, 7), Face(2, 7, 6),  // back
            Face(3, 0, 4), Face(3, 4, 7),  // left
        ]
        return Mesh(positions: p, faces: f)
    }

    /// The same box with every face owning its own corners, as a textured scan's seams leave it.
    static func splitBox(_ min: Vec3 = .zero, _ max: Vec3 = Vec3(10, 10, 10)) -> Mesh {
        let b = box(min, max)
        var positions: [Vec3] = []
        var faces: [Face] = []
        for f in b.faces {
            let base = positions.count
            positions += [b.positions[f.a], b.positions[f.b], b.positions[f.c]]
            faces.append(Face(base, base + 1, base + 2))
        }
        return Mesh(positions: positions, faces: faces)
    }

    /// A UV sphere, outward faces, closed.
    static func sphere(radius r: Double = 10, center: Vec3 = .zero, rings: Int = 24, segments: Int = 48) -> Mesh {
        var p: [Vec3] = [center + Vec3(0, 0, r)]
        for i in 1..<rings {
            let theta = Double.pi * Double(i) / Double(rings)
            for j in 0..<segments {
                let phi = 2 * Double.pi * Double(j) / Double(segments)
                p.append(center + Vec3(r * sin(theta) * cos(phi), r * sin(theta) * sin(phi), r * cos(theta)))
            }
        }
        p.append(center + Vec3(0, 0, -r))
        let south = p.count - 1
        func ring(_ i: Int, _ j: Int) -> Int { 1 + (i - 1) * segments + (j % segments) }
        var f: [Face] = []
        for j in 0..<segments { f.append(Face(0, ring(1, j), ring(1, j + 1))) }
        for i in 1..<(rings - 1) {
            for j in 0..<segments {
                let a = ring(i, j), b = ring(i + 1, j), c = ring(i + 1, j + 1), d = ring(i, j + 1)
                f.append(Face(a, b, c))
                f.append(Face(a, c, d))
            }
        }
        for j in 0..<segments { f.append(Face(south, ring(rings - 1, j + 1), ring(rings - 1, j))) }
        return Mesh(positions: p, faces: f)
    }

    /// A closed tube (annulus extruded along Z): cutting it across leaves a ring-shaped cap.
    static func tube(inner: Double = 5, outer: Double = 10, height: Double = 20, segments: Int = 32) -> Mesh {
        var p: [Vec3] = []
        for z in [0.0, height] {
            for r in [outer, inner] {
                for j in 0..<segments {
                    let a = 2 * Double.pi * Double(j) / Double(segments)
                    p.append(Vec3(r * cos(a), r * sin(a), z))
                }
            }
        }
        func v(_ top: Int, _ innerRing: Int, _ j: Int) -> Int { top * 2 * segments + innerRing * segments + (j % segments) }
        var f: [Face] = []
        for j in 0..<segments {
            // Outer wall (faces out), inner wall (faces in toward the axis).
            f += [Face(v(0, 0, j), v(0, 0, j + 1), v(1, 0, j + 1)), Face(v(0, 0, j), v(1, 0, j + 1), v(1, 0, j))]
            f += [Face(v(0, 1, j), v(1, 1, j + 1), v(0, 1, j + 1)), Face(v(0, 1, j), v(1, 1, j), v(1, 1, j + 1))]
            // Top (faces up) and bottom (faces down) rings.
            f += [Face(v(1, 0, j), v(1, 0, j + 1), v(1, 1, j + 1)), Face(v(1, 0, j), v(1, 1, j + 1), v(1, 1, j))]
            f += [Face(v(0, 0, j), v(0, 1, j + 1), v(0, 0, j + 1)), Face(v(0, 0, j), v(0, 1, j), v(0, 1, j + 1))]
        }
        return Mesh(positions: p, faces: f)
    }

    /// `mesh` without the faces whose centers satisfy `drop`: a hole.
    static func punching(_ mesh: Mesh, where drop: (Vec3) -> Bool) -> Mesh {
        Mesh(positions: mesh.positions, faces: mesh.faces.filter { f in
            let (a, b, c) = mesh.corners(f)
            return !drop((a + b + c) / 3)
        })
    }
}
