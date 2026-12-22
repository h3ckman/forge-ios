// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ProjectFormat
import Sampo3DFormats
import Sampo3DGeometry
import SwiftUI

extension ScanModelSession {
    /// A knob-like scan as Object Capture would hand it over (meters, Y up): a rounded body on
    /// a patch of tabletop, prepared by Sampo3D's core and then ready for choices (`settled()`
    /// waits for it). For previews and snapshot tests.
    static func sample() -> ScanModelSession {
        ScanModelSession(capture: .sample(), scan: sampleScan(), units: .objectCapture)
    }

    /// The review of a photo scan: 31 photos from the front half (the first straight in front),
    /// placed: the back and the top are thin. With `size`, the capture has E-AR's three LiDAR
    /// readings.
    static func sampleStart(size: Bool = false) -> ScanModelSession {
        var record = CaptureSession.sample().record
        record.photos = (1...31).map { CapturePhoto(file: ProjectLayout.photoFile(index: $0), taken: record.created) }
        if size {
            let lidar = sampleLiDARSize(taken: .now)
            record.dimensions.removeAll { d in lidar.contains { $0.prompt == d.prompt } }
            record.dimensions += lidar
        }
        let capture = CaptureSession(record: record)
        let session = ScanModelSession(capture: capture, source: .photos)
        let cameras = ([0.0] + stride(from: -100.0, through: 100, by: 7)).map { d -> SIMD3<Double> in
            let a = d * .pi / 180
            return SIMD3(0.3 * cos(a), 0.08, 0.3 * sin(a))
        }
        session.setCameras(cameras, center: .zero)
        return session
    }

    /// Overall width, depth and height from LiDAR, as E-AR's *Use* adds them: 160 × 70 × 95 mm.
    nonisolated static func sampleLiDARSize(taken: Date) -> [PartDimension] {
        [(DimensionPrompt.width, 160.0, 6.0), (.depth, 70, 5), (.height, 95, 8)].map { prompt, mm, tolerance in
            PartDimension(label: prompt.label, prompt: prompt.id,
                          readings: [DimensionReading(valueMM: mm, source: .lidar, toleranceMM: tolerance, taken: taken)])
        }
    }

    static func sampleScan() -> ViewportMesh {
        // A squashed sphere 40 mm across on a 60 × 60 × 0.4 mm slab, in meters with Y up.
        let rings = 24, segments = 48, r = 0.02
        var p: [SIMD3<Double>] = [SIMD3(0, r * 0.8 + r * 0.8 + 0.0004, 0)]
        for i in 1..<rings {
            let t = Double.pi * Double(i) / Double(rings)
            for j in 0..<segments {
                let a = 2 * Double.pi * Double(j) / Double(segments)
                p.append(SIMD3(r * sin(t) * cos(a), r * 0.8 * (1 + cos(t)) + 0.0004, r * sin(t) * sin(a)))
            }
        }
        p.append(SIMD3(0, 0.0004, 0))
        let south = p.count - 1
        func ring(_ i: Int, _ j: Int) -> Int { 1 + (i - 1) * segments + (j % segments) }
        var f: [SIMD3<Int>] = []
        for j in 0..<segments { f.append(SIMD3(0, ring(1, j + 1), ring(1, j))) }
        for i in 1..<(rings - 1) {
            for j in 0..<segments {
                f.append(SIMD3(ring(i, j), ring(i, j + 1), ring(i + 1, j + 1)))
                f.append(SIMD3(ring(i, j), ring(i + 1, j + 1), ring(i + 1, j)))
            }
        }
        for j in 0..<segments { f.append(SIMD3(south, ring(rings - 1, j), ring(rings - 1, j + 1))) }
        // The tabletop patch, Y up: a thin box under the body.
        let base = p.count, s = 0.03, h = 0.0004
        p += [SIMD3(-s, 0, -s), SIMD3(s, 0, -s), SIMD3(s, 0, s), SIMD3(-s, 0, s),
              SIMD3(-s, h, -s), SIMD3(s, h, -s), SIMD3(s, h, s), SIMD3(-s, h, s)]
        let box = [(0, 1, 2), (0, 2, 3), (4, 6, 5), (4, 7, 6), (0, 4, 5), (0, 5, 1), (1, 5, 6), (1, 6, 2), (2, 6, 7), (2, 7, 3), (3, 7, 4), (3, 4, 0)]
        f += box.map { SIMD3(base + $0.0, base + $0.1, base + $0.2) }
        let part = ViewportMesh.Part(positions: p.map(SIMD3<Float>.init), indices: f.flatMap { [UInt32($0.x), UInt32($0.y), UInt32($0.z)] })
        return ViewportMesh(parts: [part], sourceUnit: .meters, format: .usd)
    }
}

#Preview("Make a model · ready") {
    ScanModelView(session: .sample(), onUse: { _ in }, onClose: {})
}

#Preview("Make a model · landscape", traits: .landscapeLeft) {
    ScanModelView(session: .sample(), onUse: { _ in }, onClose: {})
}

#Preview("Review · photo scan") {
    ScanModelView(session: .sampleStart(size: true), onUse: { _ in }, onClose: {}, onAddPhotos: { _ in })
}

#Preview("Review · photo scan, iPad", traits: .fixedLayout(width: 1180, height: 820)) {
    ScanModelView(session: .sampleStart(size: true), onUse: { _ in }, onClose: {}, onAddPhotos: { _ in })
}

#Preview("Review · walk-around") {
    WalkAroundReviewSample(review: .sampleWalkAround)
}

#Preview("Review · walk-around, iPad", traits: .fixedLayout(width: 1180, height: 820)) {
    WalkAroundReviewSample(review: .sampleWalkAround)
}

extension ScanReview {
    /// A walk-around at the end of its first pass, the bottom not yet seen, with a LiDAR size.
    static var sampleWalkAround: ScanReview {
        ScanReview(capture: .walkAround(WalkAround(photos: 64, passes: 1, bottomSeen: false), live: true),
                   size: .lidar(in: ScanModelSession.sampleLiDARSize(taken: .now)))
    }
}

/// The walk-around review as `ObjectCaptureFlow` lays it out, with a drawn point cloud in place
/// of Object Capture's (the Simulator has no Object Capture). Previews and snapshot tests.
struct WalkAroundReviewSample: View {
    let review: ScanReview

    var body: some View {
        ScanReviewLayout {
            ZStack(alignment: .bottom) {
                SamplePointCloud()
                ScanReviewCaption(text: Text("Drag to turn · ^[\(64) photo](inflect: true)"), systemImage: "rotate.3d")
                    .padding(.bottom, 16)
            }
        } panel: {
            ScanReviewPanel(review: review, footer: "Making a model takes a few minutes, on this device.",
                            onMakeModel: {}, onNext: { _ in }, onAddPhotos: { _ in })
        }
    }
}

/// The sample scan's vertices as dots, seen a little from above.
private struct SamplePointCloud: View {
    var body: some View {
        Canvas { context, size in
            let positions = ScanModelSession.sampleScan().parts.flatMap(\.positions).map(SIMD3<Double>.init)
            let scale = min(size.width, size.height) * 0.4 / 0.03
            let center = CGPoint(x: size.width / 2, y: size.height * 0.55)
            let (sinP, cosP) = (sin(0.35), cos(0.35))
            for p in positions {
                let x = center.x + p.x * scale
                let y = center.y - (p.y * cosP - p.z * sinP) * scale
                let shade = 0.45 + 0.55 * min(1, max(0, (p.z + 0.03) / 0.06))
                context.fill(Path(ellipseIn: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)),
                             with: .color(Color(red: 0.8 * shade, green: 0.6 * shade, blue: 0.45 * shade)))
            }
        }
    }
}
