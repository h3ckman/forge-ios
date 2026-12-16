// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The G-code preview of a part, drawn in code: a round tower sliced up to `layer`, its walls in
/// the G-code feature colors, the current layer's infill drawn on top, and the layers still to
/// print as a faint ghost. It's the ground under the layer scrubber in the Gallery and previews;
/// the real preview comes from ViewportKit.
public struct LayerPreview: View {
    /// How the part is drawn.
    public enum Style: Sendable, Hashable {
        /// Walls by feature: outer wall, inner wall, top surface.
        case features
        /// Each section in the filament it's printed with, changing at `marks`.
        case filaments
        /// The walls see-through, so the infill shows all the way down.
        case cutaway
    }

    private let layer: Int
    private let layers: Int
    private let marks: [Int]
    private let style: Style

    /// - Parameters:
    ///   - layer: the highest layer shown, 1…`layers`.
    ///   - marks: layers where something changes, such as a filament; ticked on the wall.
    public init(layer: Int, layers: Int, marks: [Int] = [], style: Style = .features) {
        self.layers = max(2, layers)
        self.layer = min(max(1, layer), max(2, layers))
        self.marks = marks.sorted()
        self.style = style
    }

    public var body: some View {
        Canvas { context, size in draw(&context, size: size) }
            .background(Color(Tokens.Color.Canvas.background))
            .accessibilityElement()
            .accessibilityLabel(Text("Layer preview, \(layer) of \(layers) layers shown", bundle: .module,
                                     comment: "Drawn G-code preview: what VoiceOver reads for the picture"))
            .accessibilityAddTraits(.isImage)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        guard w > 1, h > 1 else { return }
        let cx = w / 2
        let base = h * 0.86
        let tallest = h * 0.66
        let radius = min(w * 0.22, h * 0.24)
        let tilt = 0.28
        let built = Double(layer) / Double(layers)

        // The plate under it: an ellipse with a soft edge.
        let plate = CGRect(x: cx - radius * 2.1, y: base - radius * tilt * 2.1, width: radius * 4.2, height: radius * tilt * 4.2)
        context.fill(Path(ellipseIn: plate), with: .color(.gray.opacity(0.22)))
        context.stroke(Path(ellipseIn: plate), with: .color(.gray.opacity(0.35)), lineWidth: 1)

        func ring(_ f: Double) -> CGRect {
            let r = radius * profile(f)
            let y = base - f * tallest
            return CGRect(x: cx - r, y: y - r * tilt, width: r * 2, height: r * tilt * 2)
        }

        // The layers still to print: a ghost outline.
        var ghost = Path()
        ghost.addEllipse(in: ring(1))
        for step in stride(from: built, through: 1, by: max(0.02, (1 - built) / 12)) {
            let rect = ring(step)
            ghost.move(to: CGPoint(x: rect.minX, y: rect.midY))
            ghost.addLine(to: CGPoint(x: rect.minX, y: rect.midY - tallest / 24))
            ghost.move(to: CGPoint(x: rect.maxX, y: rect.midY))
            ghost.addLine(to: CGPoint(x: rect.maxX, y: rect.midY - tallest / 24))
        }
        context.stroke(ghost, with: .color(.gray.opacity(0.3)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

        // The printed layers, one band each, bottom up, so the nearer front half covers the back.
        let shown = max(1, Int(built * 90))
        for index in 0..<shown {
            let f = Double(index + 1) / 90
            let rect = ring(f)
            let layerNumber = Int(f * Double(layers))
            let wall = wallColor(at: layerNumber)
            let opacity = style == .cutaway ? 0.28 : 1
            let front = Path(ellipseIn: rect).trimmedPath(from: 0, to: 0.5)
            let shade = 0.55 + 0.45 * Double(index % 2)
            context.stroke(front, with: .color(wall.mix(with: .black, by: 0.4 - shade * 0.3).opacity(opacity)),
                           lineWidth: max(1.2, tallest / 90 * 1.1))
            if style == .cutaway, index % 6 == 0 {
                drawInfill(&context, in: rect.insetBy(dx: rect.width * 0.08, dy: rect.height * 0.08), opacity: 0.5)
            }
        }

        // The current layer: its infill and walls, brightest.
        let top = ring(built)
        drawInfill(&context, in: top.insetBy(dx: top.width * 0.08, dy: top.height * 0.08), opacity: 1)
        context.stroke(Path(ellipseIn: top.insetBy(dx: top.width * 0.05, dy: top.height * 0.05)),
                       with: .color(Color(Tokens.GCode.Feature.innerWall)), lineWidth: 2)
        context.stroke(Path(ellipseIn: top), with: .color(wallColor(at: layer)), lineWidth: 2.5)

        // A tick on the wall at each marked layer.
        for mark in marks where mark <= layers {
            let rect = ring(Double(mark) / Double(layers))
            let shown = mark <= layer
            context.stroke(Path { path in
                path.move(to: CGPoint(x: rect.maxX + 4, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX + 16, y: rect.midY))
            }, with: .color(.primary.opacity(shown ? 0.8 : 0.35)), lineWidth: 2)
        }
    }

    private func drawInfill(_ context: inout GraphicsContext, in rect: CGRect, opacity: Double) {
        context.drawLayer { layer in
            layer.clip(to: Path(ellipseIn: rect))
            let step = max(4, rect.width / 14)
            var lines = Path()
            var x = rect.minX - rect.height
            while x < rect.maxX + rect.height {
                lines.move(to: CGPoint(x: x, y: rect.maxY))
                lines.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
                lines.move(to: CGPoint(x: x, y: rect.minY))
                lines.addLine(to: CGPoint(x: x + rect.height, y: rect.maxY))
                x += step
            }
            layer.stroke(lines, with: .color(Color(Tokens.GCode.Feature.sparseInfill).opacity(opacity)), lineWidth: 1)
        }
    }

    /// The tower's half-width at a fraction of its height, as a fraction of its base radius.
    private func profile(_ f: Double) -> Double { 1 - 0.06 * floor(f * 6) }

    private func wallColor(at layerNumber: Int) -> Color {
        switch style {
        case .features, .cutaway:
            return Color(Tokens.GCode.Feature.outerWall)
        case .filaments:
            let section = marks.filter { $0 <= layerNumber }.count
            let tools = Tokens.GCode.Tool.all
            return Color(tools[section % tools.count])
        }
    }
}

#Preview("Layer preview") {
    HStack {
        LayerPreview(layer: 128, layers: 300)
        LayerPreview(layer: 210, layers: 300, marks: [100, 200], style: .filaments)
        LayerPreview(layer: 180, layers: 300, style: .cutaway)
    }
    .frame(height: 280)
}
