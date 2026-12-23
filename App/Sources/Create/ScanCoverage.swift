// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ProjectFormat
import ProjectStore
import Sampo3DFormats
import Sampo3DGeometry
import SwiftUI

/// Words for the coverage prompts.
enum CoverageText {
    static func prompt(_ gap: PhotoCoverage.Gap) -> LocalizedStringKey {
        switch gap.side {
        case .front: "Take ^[\(gap.missing) more](inflect: true) from the front"
        case .frontLeft: "Take ^[\(gap.missing) more](inflect: true) from the front left"
        case .left: "Take ^[\(gap.missing) more](inflect: true) from the left"
        case .backLeft: "Take ^[\(gap.missing) more](inflect: true) from the back left"
        case .back: "Take ^[\(gap.missing) more](inflect: true) from the back"
        case .backRight: "Take ^[\(gap.missing) more](inflect: true) from the back right"
        case .right: "Take ^[\(gap.missing) more](inflect: true) from the right"
        case .frontRight: "Take ^[\(gap.missing) more](inflect: true) from the front right"
        case .top: "Take ^[\(gap.missing) more](inflect: true) from above"
        }
    }
}

/// Eight sides around the object seen from above (the first photo at the bottom, "front"),
/// each filled by how well it's covered, and the top in the middle. Grey until anything is
/// known.
struct CoverageRing: View {
    let fills: [PhotoCoverage.Side: Double]
    var isChecked = true

    init(coverage: PhotoCoverage) {
        fills = Dictionary(uniqueKeysWithValues: PhotoCoverage.Side.allCases.map { ($0, coverage.fill($0)) })
    }

    init(review: ScanReview) {
        fills = Dictionary(uniqueKeysWithValues: PhotoCoverage.Side.allCases.map { ($0, review.fill($0)) })
        isChecked = review.isChecked
    }

    private func fill(_ side: PhotoCoverage.Side) -> Double { fills[side] ?? 0 }
    private var thin: [PhotoCoverage.Side] { PhotoCoverage.Side.allCases.filter { fill($0) < 1 } }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2, inner = outer * 0.55
            for side in PhotoCoverage.Side.allCases where side != .top {
                // Front at the bottom, as if standing where the first photo was taken: its
                // left is on the left (angles run clockwise on screen).
                let mid = Angle.degrees(90 + Double(side.rawValue) * 45)
                var wedge = Path()
                wedge.addArc(center: center, radius: outer, startAngle: mid - .degrees(21), endAngle: mid + .degrees(21), clockwise: false)
                wedge.addArc(center: center, radius: inner, startAngle: mid + .degrees(21), endAngle: mid - .degrees(21), clockwise: true)
                wedge.closeSubpath()
                context.fill(wedge, with: .color(color(side)))
            }
            let dot = Path(ellipseIn: CGRect(x: center.x - inner * 0.6, y: center.y - inner * 0.6, width: inner * 1.2, height: inner * 1.2))
            context.fill(dot, with: .color(color(.top)))
        }
        .accessibilityElement()
        .accessibilityLabel("Coverage")
        .accessibilityValue(!isChecked ? Text("Not checked yet")
                            : thin.isEmpty ? Text("Every side covered")
                            : Text("Thin: \(thin.map { String(localized: CoverageText.resource($0)) }.formatted(.list(type: .and)))"))
    }

    private func color(_ side: PhotoCoverage.Side) -> Color {
        isChecked ? Self.color(fill(side)) : .secondary.opacity(0.3)
    }

    static func color(_ fill: Double) -> Color {
        fill >= 1 ? .green : .orange.opacity(0.3 + 0.7 * fill)
    }
}

extension CoverageText {
    static func resource(_ side: PhotoCoverage.Side) -> LocalizedStringResource {
        switch side {
        case .front: "the front"
        case .frontLeft: "the front left"
        case .left: "the left"
        case .backLeft: "the back left"
        case .back: "the back"
        case .backRight: "the back right"
        case .right: "the right"
        case .frontRight: "the front right"
        case .top: "above"
        }
    }
}

/// The scan from the front (X across, Z up) with the base cut: what's below the line goes.
struct ScanProfile: View {
    /// A mesh seen from the front: its triangles flattened onto X and Z, and its bounds.
    struct Outline: Sendable {
        let path: Path
        let min: SIMD3<Float>
        let max: SIMD3<Float>
    }

    let outline: Outline
    let flatBase: Bool
    let cutHeight: Double

    var body: some View {
        Canvas { context, size in
            let (low, high) = (SIMD3<Double>(outline.min), SIMD3<Double>(outline.max))
            let w = max(high.x - low.x, 1), h = max(high.z - low.z, 1)
            let scale = min(size.width / w, size.height / h) * 0.9
            let offsetX = (size.width - w * scale) / 2, offsetY = (size.height - h * scale) / 2
            let transform = CGAffineTransform(translationX: offsetX, y: size.height - offsetY)
                .scaledBy(x: scale, y: -scale)
                .translatedBy(x: -low.x, y: -low.z)
            context.fill(outline.path.applying(transform), with: .color(.secondary.opacity(0.55)))
            if flatBase {
                let y = size.height - offsetY - cutHeight * scale
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: size.height - y)), with: .color(.red.opacity(0.15)))
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(.red), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
        .background(.fill.quaternary, in: .rect(cornerRadius: 16))
        .accessibilityElement()
        .accessibilityLabel("Side view of the scan")
        .accessibilityValue(flatBase ? Text("Base cut \(cutHeight, format: .number.precision(.fractionLength(1))) millimeters up") : Text("No base cut"))
    }

    /// Every triangle seen from the front, at most about 40,000 of them: enough for the shape.
    /// Each is wound the same way on screen, so front and back faces add up instead of
    /// cancelling under the non-zero fill. Nil for a mesh with no triangles.
    nonisolated static func outline(of mesh: ViewportMesh) -> Outline? {
        guard let bounds = mesh.bounds else { return nil }
        var path = Path()
        let step = max(1, mesh.triangleCount / 40_000)
        var t = 0
        for part in mesh.parts {
            for i in stride(from: 0, to: part.indices.count - 2, by: 3) {
                defer { t += 1 }
                guard t % step == 0 else { continue }
                let (a, b, c) = (part.positions[Int(part.indices[i])], part.positions[Int(part.indices[i + 1])],
                                 part.positions[Int(part.indices[i + 2])])
                let turn = (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)
                guard turn != 0 else { continue }
                let (p, q) = turn > 0 ? (b, c) : (c, b)
                path.move(to: CGPoint(x: CGFloat(a.x), y: CGFloat(a.z)))
                path.addLine(to: CGPoint(x: CGFloat(p.x), y: CGFloat(p.z)))
                path.addLine(to: CGPoint(x: CGFloat(q.x), y: CGFloat(q.z)))
                path.closeSubpath()
            }
        }
        return Outline(path: path, min: bounds.min, max: bounds.max)
    }
}
