// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import MeshKit
import ProjectFormat
import SwiftUI

extension ScanModelSession {
    /// A knob-like scan as Object Capture would hand it over (meters, Y up): a rounded body on
    /// a patch of tabletop, prepared and ready for choices. For previews and snapshot tests.
    static func sample() -> ScanModelSession {
        ScanModelSession(capture: .sample(), prepared: PrintableScan(source: sampleScan(), units: .objectCapture))
    }

    static func sampleScan() -> Mesh {
        // A squashed sphere 40 mm across on a 60 × 60 × 0.4 mm slab, in meters with Y up.
        let rings = 24, segments = 48, r = 0.02
        var p: [Vec3] = [Vec3(0, r * 0.8 + r * 0.8 + 0.0004, 0)]
        for i in 1..<rings {
            let t = Double.pi * Double(i) / Double(rings)
            for j in 0..<segments {
                let a = 2 * Double.pi * Double(j) / Double(segments)
                p.append(Vec3(r * sin(t) * cos(a), r * 0.8 * (1 + cos(t)) + 0.0004, r * sin(t) * sin(a)))
            }
        }
        p.append(Vec3(0, 0.0004, 0))
        let south = p.count - 1
        func ring(_ i: Int, _ j: Int) -> Int { 1 + (i - 1) * segments + (j % segments) }
        var f: [Face] = []
        for j in 0..<segments { f.append(Face(0, ring(1, j + 1), ring(1, j))) }
        for i in 1..<(rings - 1) {
            for j in 0..<segments {
                f.append(Face(ring(i, j), ring(i, j + 1), ring(i + 1, j + 1)))
                f.append(Face(ring(i, j), ring(i + 1, j + 1), ring(i + 1, j)))
            }
        }
        for j in 0..<segments { f.append(Face(south, ring(rings - 1, j), ring(rings - 1, j + 1))) }
        // The tabletop patch, Y up: a thin box under the body.
        let base = p.count, s = 0.03, h = 0.0004
        p += [Vec3(-s, 0, -s), Vec3(s, 0, -s), Vec3(s, 0, s), Vec3(-s, 0, s),
              Vec3(-s, h, -s), Vec3(s, h, -s), Vec3(s, h, s), Vec3(-s, h, s)]
        let box = [(0, 1, 2), (0, 2, 3), (4, 6, 5), (4, 7, 6), (0, 4, 5), (0, 5, 1), (1, 5, 6), (1, 6, 2), (2, 6, 7), (2, 7, 3), (3, 7, 4), (3, 4, 0)]
        f += box.map { Face(base + $0.0, base + $0.1, base + $0.2) }
        return Mesh(positions: p, faces: f)
    }
}

#Preview("Make a model · ready") {
    ScanModelView(session: .sample(), onUse: { _ in }, onClose: {})
}

#Preview("Make a model · landscape", traits: .landscapeLeft) {
    ScanModelView(session: .sample(), onUse: { _ in }, onClose: {})
}

#Preview("Make a model · start") {
    ScanModelView(session: ScanModelSession(capture: .sample(), source: .objectCapture), onUse: { _ in }, onClose: {})
}
