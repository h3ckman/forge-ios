// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where a point on the build plate lands in a view, and back: the plate seen in perspective from
/// the front and a little above, as the plate editor's default camera sees it. Plate coordinates
/// are millimeters, x from the left edge and y from the back edge toward you.
///
/// It's a drawing of the 3D canvas for the kit's own use (the plate backdrop, transform handles),
/// not the canvas itself: that comes from ViewportKit.
public struct PlateProjection: Sendable, Equatable {
    public let size: CGSize
    /// The plate's size in millimeters.
    public let plate: CGSize
    private let frontWidth: Double
    private let frontY: Double
    private let horizon: Double
    /// How much farther the back edge is than the front, which sets how much it narrows.
    private let farDepth = 1.55

    public init(size: CGSize, plate: CGSize = CGSize(width: 220, height: 220)) {
        self.size = size
        self.plate = plate
        frontWidth = min(size.width * 0.84, size.height * 1.3)
        let depth = frontWidth * 0.4
        let center = size.height * 0.58
        let backY = center - depth / 2
        frontY = center + depth / 2
        horizon = (backY * farDepth - frontY) / (farDepth - 1)
    }

    /// 1 at the front edge, `farDepth` at the back.
    private func distance(_ y: Double) -> Double { 1 + (farDepth - 1) * (1 - y / plate.height) }

    /// The view point for a plate point, in millimeters.
    public func point(_ mm: CGPoint) -> CGPoint {
        let z = distance(mm.y)
        let width = frontWidth / z
        return CGPoint(x: size.width / 2 + (mm.x / plate.width - 0.5) * width, y: horizon + (frontY - horizon) / z)
    }

    /// The plate point under a view point, in millimeters (it can lie off the plate).
    public func millimeters(at point: CGPoint) -> CGPoint {
        let z = max(0.2, (frontY - horizon) / max(1, point.y - horizon))
        let width = frontWidth / z
        let x = ((point.x - size.width / 2) / width + 0.5) * plate.width
        let y = plate.height * (1 - (z - 1) / (farDepth - 1))
        return CGPoint(x: x, y: y)
    }

    /// View points per millimeter across the plate at a plate point; heights use it too.
    public func scale(at mm: CGPoint) -> Double { frontWidth / distance(mm.y) / plate.width }
}

/// A part standing on the plate, as plain values.
public struct PlatePart: Identifiable, Sendable, Hashable {
    public enum Shape: Sendable, Hashable {
        /// A block, width by depth by height in millimeters.
        case box(width: Double, depth: Double, height: Double)
        /// A round part, radius and height in millimeters.
        case cylinder(radius: Double, height: Double)
    }

    public var id: String
    public var shape: Shape
    /// The center of its footprint, in plate millimeters.
    public var center: CGPoint
    /// Turned about its vertical axis, in degrees.
    public var rotation: Double
    public var scale: Double
    /// The filament's color: a thing's own color (rule 32).
    public var color: Color

    public init(id: String, shape: Shape, center: CGPoint, rotation: Double = 0, scale: Double = 1, color: Color) {
        self.id = id
        self.shape = shape
        self.center = center
        self.rotation = rotation
        self.scale = scale
        self.color = color
    }

    /// The footprint's corners in plate millimeters, turned and scaled.
    public var footprint: [CGPoint] {
        let (halfWidth, halfDepth): (Double, Double) = switch shape {
        case .box(let width, let depth, _): (width / 2, depth / 2)
        case .cylinder(let radius, _): (radius, radius)
        }
        let angle = rotation * .pi / 180
        return [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].map { corner in
            let x = corner.0 * halfWidth * scale, y = corner.1 * halfDepth * scale
            return CGPoint(x: center.x + x * cos(angle) - y * sin(angle), y: center.y + x * sin(angle) + y * cos(angle))
        }
    }

    public var height: Double {
        switch shape {
        case .box(_, _, let height), .cylinder(_, let height): height * scale
        }
    }

    /// Two parts to fill a plate: a calibration cube and a temperature tower.
    public static let samples: [PlatePart] = [
        PlatePart(id: "cube", shape: .box(width: 40, depth: 40, height: 40), center: CGPoint(x: 72, y: 128), rotation: 18,
                  color: Color(Tokens.GCode.Tool.tool1)),
        PlatePart(id: "tower", shape: .cylinder(radius: 20, height: 74), center: CGPoint(x: 150, y: 86),
                  color: Color(Tokens.GCode.Tool.tool2)),
    ]
}

/// The build plate in perspective, on the 3D canvas's background, with its grid and the parts on
/// it, drawn in code: the plate backdrop, and the ground under the transform handles.
public struct BuildPlate: View {
    private let parts: [PlatePart]
    private let plate: CGSize
    private let selection: String?

    /// - Parameter selection: the part drawn as selected, with an outline in the tint.
    public init(parts: [PlatePart] = PlatePart.samples, plate: CGSize = CGSize(width: 220, height: 220), selection: String? = nil) {
        self.parts = parts
        self.plate = plate
        self.selection = selection
    }

    public var body: some View {
        Canvas { context, size in
            let projection = PlateProjection(size: size, plate: plate)
            drawPlate(&context, projection)
            for part in parts.sorted(by: { $0.center.y < $1.center.y }) {
                drawPart(part, &context, projection, selected: part.id == selection)
            }
        }
        .background(Color(Tokens.Color.Canvas.background))
        .accessibilityElement()
        .accessibilityLabel(Text("Build plate with \(parts.count) parts", bundle: .module,
                                 comment: "Drawn build plate: what VoiceOver reads for the picture"))
        .accessibilityAddTraits(.isImage)
    }

    private func drawPlate(_ context: inout GraphicsContext, _ projection: PlateProjection) {
        let corners = [CGPoint(x: 0, y: 0), CGPoint(x: plate.width, y: 0), CGPoint(x: plate.width, y: plate.height),
                       CGPoint(x: 0, y: plate.height)].map(projection.point)
        var outline = Path()
        outline.addLines(corners)
        outline.closeSubpath()

        // The plate's thickness along its front edge, then its textured top.
        let lip = max(3, projection.scale(at: CGPoint(x: 0, y: plate.height)) * 4)
        var edge = Path()
        edge.addLines([corners[3], corners[2], CGPoint(x: corners[2].x, y: corners[2].y + lip),
                       CGPoint(x: corners[3].x, y: corners[3].y + lip)])
        edge.closeSubpath()
        context.fill(edge, with: .color(Color(white: 0.42)))
        context.fill(outline, with: .linearGradient(Gradient(colors: [Color(white: 0.2), Color(white: 0.27)]),
                                                    startPoint: corners[0], endPoint: corners[3]))

        for millimeter in stride(from: 10.0, to: plate.width, by: 10) {
            let major = millimeter.truncatingRemainder(dividingBy: 50) == 0
            context.stroke(Path { path in
                path.move(to: projection.point(CGPoint(x: millimeter, y: 0)))
                path.addLine(to: projection.point(CGPoint(x: millimeter, y: plate.height)))
            }, with: .color(.white.opacity(major ? 0.2 : 0.07)), lineWidth: major ? 1 : 0.5)
        }
        for millimeter in stride(from: 10.0, to: plate.height, by: 10) {
            let major = millimeter.truncatingRemainder(dividingBy: 50) == 0
            context.stroke(Path { path in
                path.move(to: projection.point(CGPoint(x: 0, y: millimeter)))
                path.addLine(to: projection.point(CGPoint(x: plate.width, y: millimeter)))
            }, with: .color(.white.opacity(major ? 0.2 : 0.07)), lineWidth: major ? 1 : 0.5)
        }
        context.stroke(outline, with: .color(.white.opacity(0.3)), lineWidth: 1)
    }

    private func drawPart(_ part: PlatePart, _ context: inout GraphicsContext, _ projection: PlateProjection, selected: Bool) {
        let rise = projection.scale(at: part.center) * part.height
        let footprint = part.footprint

        context.drawLayer { layer in
            layer.addFilter(.blur(radius: max(2, rise * 0.08)))
            var shadow = Path()
            shadow.addLines(footprint.map { projection.point(CGPoint(x: $0.x + 4, y: $0.y + 4)) })
            shadow.closeSubpath()
            layer.fill(shadow, with: .color(.black.opacity(0.45)))
        }

        switch part.shape {
        case .box:
            let bottom = footprint.map(projection.point)
            let top = bottom.map { CGPoint(x: $0.x, y: $0.y - rise) }
            // Sides back to front, so the nearer ones cover the farther; each lit by where it faces.
            let sides = (0..<4).map { index in (index, (footprint[index].y + footprint[(index + 1) % 4].y) / 2) }
            for (index, _) in sides.sorted(by: { $0.1 < $1.1 }) {
                let next = (index + 1) % 4
                var face = Path()
                face.addLines([bottom[index], bottom[next], top[next], top[index]])
                face.closeSubpath()
                let dx = footprint[next].x - footprint[index].x, dy = footprint[next].y - footprint[index].y
                let facing = (dx - dy) / max(1, hypot(dx, dy))
                context.fill(face, with: .color(part.color.mix(with: .black, by: 0.42 - facing * 0.18)))
            }
            var cap = Path()
            cap.addLines(top)
            cap.closeSubpath()
            context.fill(cap, with: .color(part.color))
            if selected { context.stroke(cap, with: .style(.tint), lineWidth: 2) }
        case .cylinder(let radius, _):
            let center = projection.point(part.center)
            let r = radius * part.scale
            let across = projection.scale(at: part.center) * r
            let deep = abs(projection.point(CGPoint(x: part.center.x, y: part.center.y + r)).y
                           - projection.point(CGPoint(x: part.center.x, y: part.center.y - r)).y) / 2
            let base = CGRect(x: center.x - across, y: center.y - deep, width: across * 2, height: deep * 2)
            let cap = base.offsetBy(dx: 0, dy: -rise)
            var side = Path()
            side.addRect(CGRect(x: base.minX, y: cap.midY, width: base.width, height: rise))
            side.addEllipse(in: base)
            context.fill(side, with: .linearGradient(
                Gradient(colors: [part.color.mix(with: .black, by: 0.55), part.color.mix(with: .black, by: 0.15),
                                  part.color.mix(with: .black, by: 0.45)]),
                startPoint: CGPoint(x: base.minX, y: 0), endPoint: CGPoint(x: base.maxX, y: 0)))
            for ring in stride(from: 1.0, to: 6, by: 1) {
                let y = rise * ring / 6
                context.stroke(Path(ellipseIn: base.offsetBy(dx: 0, dy: -y)).trimmedPath(from: 0, to: 0.5),
                               with: .color(.black.opacity(0.18)), lineWidth: 1)
            }
            context.fill(Path(ellipseIn: cap), with: .color(part.color.mix(with: .white, by: 0.1)))
            if selected { context.stroke(Path(ellipseIn: cap), with: .style(.tint), lineWidth: 2) }
        }
    }
}

#Preview("Build plate") {
    BuildPlate(selection: "cube").frame(height: 320)
}
