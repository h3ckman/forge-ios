// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import simd
@testable import ModelViewer

/// An octahedron with its six corners `r` mm from the center along the axes.
private func octahedron(_ r: Float) -> TriangleMesh {
    let p: [SIMD3<Float>] = [[r, 0, 0], [-r, 0, 0], [0, r, 0], [0, -r, 0], [0, 0, r], [0, 0, -r]]
    let i: [UInt32] = [0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5]
    return TriangleMesh(positions: p, indices: i)
}

/// The fit check measures the transformed mesh, not a transformed bounding box (forge-ios#58).
@Suite("Fit") struct FitTests {
    private func object(_ mesh: TriangleMesh, degreesAboutZ: Double = 0, at position: SIMD3<Double>) -> PlateObject {
        let t = ObjectTransform(position: position, rotation: simd_quatd(angle: degreesAboutZ * .pi / 180, axis: [0, 0, 1]))
        return PlateObject(name: "o", mesh: mesh, transform: t)
    }

    @Test func turnedObjectThatFitsIsNotFlagged() {
        // 240 mm corner to corner: too wide for a 235 mm bed square on, 170 mm turned 45°.
        // Turning its bounding box instead would claim 339 mm and flag it.
        let plate = Plate()
        let mesh = octahedron(120)
        let center = SIMD3<Double>(117.5, 117.5, 120)
        #expect(plate.fit(of: object(mesh, at: center)) == .outside([.left, .right, .front, .back]))
        let turned = object(mesh, degreesAboutZ: 45, at: center)
        #expect(abs(turned.worldBounds.size.x - 240 / 2.0.squareRoot()) < 0.01)
        #expect(plate.fit(of: turned) == .fits)
    }

    @Test func partOverTheEdgeIsFlaggedOnThatSide() {
        let plate = Plate()
        let mesh = TriangleMesh.box(size: [40, 40, 40])
        // Mostly over the bed, 5 mm past the right edge.
        #expect(plate.fit(of: object(mesh, at: [220, 117.5, 20])) == .outside([.right]))
        #expect(plate.fit(of: object(mesh, at: [215, 117.5, 20])) == .fits)
    }

    @Test func cachedBoundsFollowPositionAndRotation() {
        let mesh = octahedron(10)
        let a = object(mesh, at: [50, 50, 10]).worldBounds
        let moved = object(mesh, at: [80, 60, 10]).worldBounds
        #expect(moved.min == a.min + [30, 10, 0])
        // A second object sharing the mesh, turned differently, gets its own bounds.
        let turned = object(mesh, degreesAboutZ: 45, at: [50, 50, 10]).worldBounds
        #expect(abs(turned.size.x - 20 / 2.0.squareRoot()) < 0.01)
        #expect(object(mesh, at: [50, 50, 10]).worldBounds == a)
    }
}
