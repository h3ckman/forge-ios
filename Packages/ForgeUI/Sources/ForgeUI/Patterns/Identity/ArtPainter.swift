// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Draws an `ArtRecipe` into a `Canvas`. Every choice comes from the recipe's seed: the overall
/// choices (scale, angle, where the light falls) from one stream drawn in a fixed order, and
/// anything per cell or per tile from a hash of its position, so the same recipe draws the
/// same picture at every size. Sizes are in `u`, a hundredth of the shorter side.
struct ArtPainter {
    private let recipe: ArtRecipe
    private let size: CGSize
    private let palette: ArtPalette
    private var random: ArtRandom
    private let noise: ArtNoise
    private let backdropAngle: Double
    private let glowPoint: CGPoint

    init(recipe: ArtRecipe, size: CGSize, environment: EnvironmentValues) {
        self.recipe = recipe
        self.size = size
        palette = ArtPalette(base: ArtRGB(recipe.color.color, in: environment),
                             companion: ArtRGB(recipe.color.companion, in: environment))
        let salt = UInt64(ArtMotif.allCases.firstIndex(of: recipe.motif) ?? 0) &* 0x9E37_79B9_7F4A_7C15
        var random = ArtRandom(seed: recipe.seed ^ salt)
        noise = ArtNoise(seed: recipe.seed ^ 0xA076_1D64_78BD_642F)
        backdropAngle = random.range(0.2, 1.2)
        glowPoint = CGPoint(x: random.range(0.15, 0.85), y: random.range(0.1, 0.45))
        self.random = random
    }

    private var w: Double { size.width }
    private var h: Double { size.height }
    private var u: Double { min(w, h) / 100 }
    private var bounds: CGRect { CGRect(origin: .zero, size: size) }

    mutating func paint(_ context: inout GraphicsContext) {
        let ctx = context
        switch recipe.motif {
        case .gyroid: gyroid(ctx)
        case .honeycomb: honeycomb(ctx)
        case .lightning: lightning(ctx)
        case .rectilinear: rectilinear(ctx)
        case .frame: frame(ctx)
        case .bedSlinger: bedSlinger(ctx)
        case .hotend: hotend(ctx)
        case .wireframe: wireframe(ctx)
        case .terrain: terrain(ctx)
        case .surface: surface(ctx)
        case .dice: dice(ctx)
        case .hexMap: hexMap(ctx)
        case .runes: runes(ctx)
        case .waves: waves(ctx)
        case .contours: contours(ctx)
        case .halftone: halftone(ctx)
        case .truchet: truchet(ctx)
        }
        vignette(ctx, strength: recipe.category == .patterns ? 0.2 : 0.34)
    }

    // MARK: - Grounds

    /// A two-tone gradient with a soft light: deep for line art, vivid for patterns.
    private func backdrop(_ ctx: GraphicsContext, vivid: Bool = false) {
        let p = palette
        let colors = vivid
            ? [p.base.mix(.black, 0.18).color(), p.companion.mix(.black, 0.38).color()]
            : [p.deep.color(), p.deep2.color()]
        let dx = cos(backdropAngle) * w / 2, dy = sin(backdropAngle) * h / 2
        ctx.fill(Path(bounds), with: .linearGradient(Gradient(colors: colors),
                                                     startPoint: CGPoint(x: w / 2 - dx, y: h / 2 - dy),
                                                     endPoint: CGPoint(x: w / 2 + dx, y: h / 2 + dy)))
        let center = CGPoint(x: glowPoint.x * w, y: glowPoint.y * h)
        ctx.fill(Path(bounds), with: .radialGradient(
            Gradient(colors: [p.glow.color(vivid ? 0.34 : 0.26), p.glow.color(0)]),
            center: center, startRadius: 0, endRadius: max(w, h) * 0.8))
    }

    private func vignette(_ ctx: GraphicsContext, strength: Double) {
        ctx.fill(Path(bounds), with: .radialGradient(
            Gradient(colors: [.black.opacity(0), .black.opacity(strength)]),
            center: CGPoint(x: w / 2, y: h / 2), startRadius: min(w, h) * 0.3, endRadius: hypot(w, h) * 0.62))
    }

    /// Faint drafting paper: minor lines every 5u, major every 25u.
    private func blueprintGrid(_ ctx: GraphicsContext) {
        var minor = Path(), major = Path()
        let step = 5 * u
        var index = 0
        var x = 0.0
        while x <= w {
            let line = [CGPoint(x: x, y: 0), CGPoint(x: x, y: h)]
            if index % 5 == 0 { major.addLines(line) } else { minor.addLines(line) }
            x += step
            index += 1
        }
        index = 0
        var y = 0.0
        while y <= h {
            let line = [CGPoint(x: 0, y: y), CGPoint(x: w, y: y)]
            if index % 5 == 0 { major.addLines(line) } else { minor.addLines(line) }
            y += step
            index += 1
        }
        ctx.stroke(minor, with: .color(palette.ink.color(0.05)), lineWidth: max(0.5, 0.25 * u))
        ctx.stroke(major, with: .color(palette.ink.color(0.1)), lineWidth: max(0.5, 0.35 * u))
    }

    /// The hot nozzle: a warm point with a halo.
    private func nozzleGlow(_ ctx: GraphicsContext, at point: CGPoint, radius: Double? = nil) {
        let r = radius ?? 14 * u
        let hot = ArtRGB(r: 1, g: 0.9, b: 0.72)
        ctx.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [hot.color(0.95), palette.glow.color(0.4), palette.glow.color(0)]),
                                       center: point, startRadius: 0, endRadius: r))
        let dot = 1.4 * u
        ctx.fill(Path(ellipseIn: CGRect(x: point.x - dot, y: point.y - dot, width: dot * 2, height: dot * 2)),
                 with: .color(.white))
    }

    /// Strokes a path twice: a wide, faint halo, then the line.
    private func glowStroke(_ ctx: GraphicsContext, _ path: Path, color: ArtRGB, width: Double, opacity: Double = 1,
                            halo: ArtRGB? = nil) {
        ctx.stroke(path, with: .color((halo ?? palette.glow).color(0.16 * opacity)),
                   style: StrokeStyle(lineWidth: width * 4, lineCap: .round, lineJoin: .round))
        ctx.stroke(path, with: .color(color.color(opacity)),
                   style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    // MARK: - Printing

    private mutating func gyroid(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let periods = random.range(2.3, 3.6)
        let k = periods * 2 * .pi / min(w, h)
        let slice = random.range(0, 2 * .pi)
        let angle = random.range(-0.7, 0.7)
        let (cosA, sinA) = (cos(angle), sin(angle))
        let (w, h) = (self.w, self.h)
        func field(_ z: Double) -> (Double, Double) -> Double {
            { x, y in
                let dx = x - w / 2, dy = y - h / 2
                let gx = (dx * cosA - dy * sinA) * k, gy = (dx * sinA + dy * cosA) * k
                return sin(gx) * cos(gy) + sin(gy) * cos(z) + sin(z) * cos(gx)
            }
        }
        let cols = gridColumns
        let below = ScalarGrid(size: size, columns: cols, field(slice + 0.7))
        let layer = ScalarGrid(size: size, columns: cols, field(slice))

        // The layer underneath, a little offset, in the companion tone.
        ctx.stroke(below.contour(0).offsetBy(dx: 1.6 * u, dy: 2.2 * u),
                   with: .color(palette.companionLight.color(0.24)), lineWidth: 1.1 * u)
        for level in [-0.85, -0.45, 0.45, 0.85] {
            ctx.stroke(layer.contour(level), with: .color(palette.light.color(abs(level) > 0.6 ? 0.16 : 0.28)),
                       lineWidth: 0.6 * u)
        }
        glowStroke(ctx, layer.contour(0), color: palette.ink, width: 1.5 * u)
    }

    private mutating func honeycomb(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let radius = min(w, h) / random.range(5.5, 8)
        let slope = random.range(-0.35, 0.35)
        let progress = random.range(0.38, 0.62)
        let nozzleAt = random.range(0.3, 0.7)
        let (w, h) = (self.w, self.h)
        func boundary(_ x: Double) -> Double { h * progress + slope * (x - w / 2) }
        let root3 = 3.0.squareRoot()
        let rows = Int(h / (1.5 * radius)) + 2, cols = Int(w / (root3 * radius)) + 2

        var printed = Path(), unprinted = Path(), solid = Path()
        for row in -1...rows {
            for col in -1...cols {
                let center = CGPoint(x: Double(col) * root3 * radius + (row.isOdd ? root3 * radius / 2 : 0),
                                     y: Double(row) * 1.5 * radius)
                let cell = Path.polygon(center: center, radius: radius, sides: 6, rotation: -.pi / 2)
                if center.y > boundary(center.x) {
                    printed.addPath(cell)
                    if noise.cell(col, row, salt: 1) < 0.14 {
                        solid.addPath(.polygon(center: center, radius: radius * 0.74, sides: 6, rotation: -.pi / 2))
                    }
                } else {
                    unprinted.addPath(cell)
                }
            }
        }
        ctx.fill(printed, with: .color(palette.light.color(0.05)))
        ctx.fill(solid, with: .color(palette.light.color(0.24)))
        ctx.stroke(unprinted, with: .color(palette.ink.color(0.13)),
                   style: StrokeStyle(lineWidth: 0.7 * u, lineCap: .round, dash: [1.4 * u, 2.2 * u]))
        glowStroke(ctx, printed, color: palette.ink, width: 1.3 * u, opacity: 0.92)
        let x = w * nozzleAt
        nozzleGlow(ctx, at: CGPoint(x: x, y: boundary(x)))
    }

    private mutating func lightning(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let skin = h * random.range(0.1, 0.16)
        let roots = 4 + random.int(3)
        var skinLines = Path()
        var y = 1.6 * u
        while y < skin {
            skinLines.addLines([CGPoint(x: 0, y: y), CGPoint(x: w, y: y)])
            y += 1.8 * u
        }
        ctx.stroke(skinLines, with: .color(palette.light.color(0.3)), lineWidth: 0.7 * u)
        var edge = Path()
        edge.addLines([CGPoint(x: 0, y: skin), CGPoint(x: w, y: skin)])
        glowStroke(ctx, edge, color: palette.ink, width: 1.4 * u, opacity: 0.85)

        var generations = Array(repeating: Path(), count: 5)
        var joints = Path()
        let step = min(w, h)
        for index in 0..<roots {
            var branch = ArtRandom(seed: recipe.seed &+ UInt64(index + 1) &* 7_919)
            let start = CGPoint(x: w * (Double(index) + 0.5 + branch.range(-0.3, 0.3)) / Double(roots), y: skin)
            joints.addEllipse(in: CGRect(x: start.x - 1.6 * u, y: start.y - 1.6 * u, width: 3.2 * u, height: 3.2 * u))
            var stack: [(point: CGPoint, angle: Double, generation: Int)] = [(start, .pi / 2, 0)]
            while let twig = stack.popLast() {
                var point = twig.point, angle = twig.angle
                let limit = twig.generation == 0 ? 80 : 3 + branch.int(7)
                for _ in 0..<limit where point.y < h + 4 * u && point.x > -10 * u && point.x < w + 10 * u {
                    angle += branch.range(-0.34, 0.34)
                    angle = angle * 0.82 + (.pi / 2) * 0.18
                    let length = branch.range(0.035, 0.07) * step
                    let next = CGPoint(x: point.x + cos(angle) * length, y: point.y + sin(angle) * length)
                    generations[twig.generation].addLines([point, next])
                    if twig.generation < 4, branch.chance(0.22) {
                        stack.append((next, angle + (branch.chance(0.5) ? 1 : -1) * branch.range(0.45, 0.85), twig.generation + 1))
                    }
                    point = next
                }
            }
        }
        let widths = [2.4, 1.6, 1.1, 0.8, 0.6]
        let opacities = [1, 0.9, 0.75, 0.6, 0.5]
        for generation in (0..<5).reversed() {
            glowStroke(ctx, generations[generation], color: palette.ink, width: widths[generation] * u,
                       opacity: opacities[generation])
        }
        ctx.fill(joints, with: .color(palette.ink.color()))
    }

    private mutating func rectilinear(_ ctx: GraphicsContext) {
        backdrop(ctx)
        // The build plate's grid.
        var plate = Path()
        let pitch = min(w, h) / 9
        var x = (w.truncatingRemainder(dividingBy: pitch)) / 2
        while x < w { plate.addLines([CGPoint(x: x, y: 0), CGPoint(x: x, y: h)]); x += pitch }
        var y = (h.truncatingRemainder(dividingBy: pitch)) / 2
        while y < h { plate.addLines([CGPoint(x: 0, y: y), CGPoint(x: w, y: y)]); y += pitch }
        ctx.stroke(plate, with: .color(palette.ink.color(0.07)), lineWidth: 0.4 * u)

        // Up to three parts, placed so they don't touch.
        var parts: [(rect: CGRect, round: Bool)] = []
        for attempt in 0..<40 where parts.count < 3 {
            let side = min(w, h) * random.range(0.28, 0.44)
            let round = attempt > 0 && random.chance(0.4)
            let width = round ? side : side * random.range(0.8, 1.5)
            let center = CGPoint(x: w * random.range(0.18, 0.82), y: h * random.range(0.25, 0.75))
            let rect = CGRect(x: center.x - width / 2, y: center.y - side / 2, width: width, height: side)
            guard bounds.insetBy(dx: 3 * u, dy: 3 * u).contains(rect),
                  !parts.contains(where: { $0.rect.insetBy(dx: -6 * u, dy: -6 * u).intersects(rect) }) else { continue }
            parts.append((rect, round))
        }
        let wall = 1.9 * u
        for (index, part) in parts.enumerated() {
            let corner = min(part.rect.width, part.rect.height) * 0.18
            func outline(_ rect: CGRect) -> Path {
                part.round ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: max(0, corner - (part.rect.width - rect.width) / 2))
            }
            ctx.stroke(outline(part.rect.insetBy(dx: -4 * u, dy: -4 * u)), with: .color(palette.light.color(0.3)),
                       style: StrokeStyle(lineWidth: 0.6 * u, dash: [1.2 * u, 1.8 * u]))
            let inner = part.rect.insetBy(dx: wall * 3 + 0.6 * u, dy: wall * 3 + 0.6 * u)
            let rising = index.isMultiple(of: 2)
            let spacing = random.range(2.4, 3.2) * u
            let doneTo = index == 0 ? part.rect.minY + part.rect.height * random.range(0.35, 0.75) : part.rect.maxY + 1
            ctx.drawLayer { layer in
                layer.clip(to: outline(inner))
                layer.stroke(Path.hatch(inner, spacing: spacing, rising: !rising), with: .color(palette.light.color(0.16)),
                             lineWidth: 0.6 * u)
                layer.clip(to: Path(CGRect(x: 0, y: 0, width: w, height: doneTo)))
                layer.stroke(Path.hatch(inner, spacing: spacing, rising: rising), with: .color(palette.light.color(0.85)),
                             style: StrokeStyle(lineWidth: 0.95 * u, lineCap: .round))
            }
            var walls = Path()
            for loop in 0..<3 {
                walls.addPath(outline(part.rect.insetBy(dx: Double(loop) * wall, dy: Double(loop) * wall)))
            }
            glowStroke(ctx, walls, color: palette.ink, width: 1.1 * u, opacity: 0.9)
            if index == 0 {
                nozzleGlow(ctx, at: CGPoint(x: inner.minX + inner.width * random.range(0.2, 0.8), y: doneTo))
            }
        }
    }

    // MARK: - Printer hardware

    private mutating func frame(_ ctx: GraphicsContext) {
        backdrop(ctx)
        blueprintGrid(ctx)
        let height = 2.1
        let camera = Camera3D(yaw: random.range(0.5, 0.85) * (random.chance(0.5) ? 1 : -1),
                              pitch: random.range(0.3, 0.46), distance: 7, center: Vec3(0, height / 2, 0))
        let bedY = random.range(0.55, 1.15)
        let beamZ = random.range(-0.5, 0.5)
        let headX = random.range(-0.5, 0.5)
        let printHeight = random.range(0.18, 0.4)

        var drawing = LineArt3D(camera: camera)
        // The bed, its print and its arms.
        drawing.add([Vec3(-0.85, bedY, -0.85), Vec3(0.85, bedY, -0.85), Vec3(0.85, bedY, 0.85), Vec3(-0.85, bedY, 0.85)],
                    closed: true, width: 1.2, opacity: 0.9, fill: 0.14)
        drawing.box(Vec3(-0.28, bedY, -0.22), Vec3(0.2, bedY + printHeight, 0.26), width: 0.9, opacity: 0.85, fill: 0.22)
        drawing.add([Vec3(-0.5, bedY, 0.85), Vec3(-0.5, bedY, 1)], width: 1.4, opacity: 0.7)
        drawing.add([Vec3(0.5, bedY, 0.85), Vec3(0.5, bedY, 1)], width: 1.4, opacity: 0.7)
        // Lead screws.
        for x in [-0.5, 0.5] {
            drawing.add([Vec3(x, 0, 1), Vec3(x, height, 1)], width: 0.9, opacity: 0.55, dash: [0.8, 0.8])
        }
        // The frame.
        drawing.box(Vec3(-1, 0, -1), Vec3(1, height, 1), width: 2.3, opacity: 0.95, corners: true)
        // The gantry: Y rails, the X beam, the toolhead.
        let top = height - 0.12
        drawing.add([Vec3(-0.9, top, -0.92), Vec3(-0.9, top, 0.92)], width: 1.6, opacity: 0.85)
        drawing.add([Vec3(0.9, top, -0.92), Vec3(0.9, top, 0.92)], width: 1.6, opacity: 0.85)
        drawing.add([Vec3(-0.9, top, beamZ), Vec3(0.9, top, beamZ)], width: 2, opacity: 0.95)
        drawing.add([Vec3(headX, top, beamZ), Vec3(-1, height, 1)], width: 0.5, opacity: 0.4)
        drawing.add([Vec3(headX, top, beamZ), Vec3(1, height, 1)], width: 0.5, opacity: 0.4)
        drawing.box(Vec3(headX - 0.12, top - 0.26, beamZ - 0.1), Vec3(headX + 0.12, top + 0.04, beamZ + 0.1),
                    width: 1.1, opacity: 0.95, fill: 0.45)
        drawing.add([Vec3(headX, top - 0.26, beamZ), Vec3(headX, top - 0.36, beamZ)], width: 1.4, opacity: 1)
        // A dimension line along the front.
        drawing.add([Vec3(-1, -0.22, -1), Vec3(1, -0.22, -1)], width: 0.6, opacity: 0.5)
        drawing.add([Vec3(-1, -0.3, -1), Vec3(-1, -0.05, -1)], width: 0.6, opacity: 0.5)
        drawing.add([Vec3(1, -0.3, -1), Vec3(1, -0.05, -1)], width: 0.6, opacity: 0.5)

        let fit = drawing.fit(in: bounds.insetBy(dx: w * 0.12, dy: h * 0.12))
        drawing.draw(ctx, fit: fit, palette: palette, unit: u)
        nozzleGlow(ctx, at: fit(camera.project(Vec3(headX, top - 0.38, beamZ)).point), radius: 9 * u)
    }

    private mutating func bedSlinger(_ ctx: GraphicsContext) {
        backdrop(ctx)
        blueprintGrid(ctx)
        let camera = Camera3D(yaw: random.range(0.3, 0.6) * (random.chance(0.5) ? 1 : -1),
                              pitch: random.range(0.18, 0.32), distance: 8, center: Vec3(0, 1.25, 0))
        let bedZ = random.range(-0.3, 0.3)
        let vaseHeight = random.range(0.35, 0.6)
        let gantryY = 0.3 + vaseHeight + 0.42
        let headX = random.range(-0.15, 0.15)

        var drawing = LineArt3D(camera: camera)
        // The base: two rails and their feet.
        for x in [-0.55, 0.55] {
            drawing.add([Vec3(x, 0.1, -1), Vec3(x, 0.1, 1)], width: 2, opacity: 0.9)
        }
        drawing.add([Vec3(-1.15, 0, 0), Vec3(1.15, 0, 0)], width: 2.2, opacity: 0.9)
        drawing.add([Vec3(-0.6, 0.1, -1), Vec3(0.6, 0.1, -1)], width: 1.4, opacity: 0.8)
        drawing.add([Vec3(-0.6, 0.1, 1), Vec3(0.6, 0.1, 1)], width: 1.4, opacity: 0.8)
        // The bed and a vase printing on it, layer by layer.
        drawing.add([Vec3(-0.8, 0.3, bedZ - 0.8), Vec3(0.8, 0.3, bedZ - 0.8), Vec3(0.8, 0.3, bedZ + 0.8),
                     Vec3(-0.8, 0.3, bedZ + 0.8)], closed: true, width: 1.3, opacity: 0.95, fill: 0.16)
        let layers = 14
        for layer in 0...layers {
            let t = Double(layer) / Double(layers)
            let radius = 0.2 + 0.08 * sin(t * .pi * 1.4 + 0.4)
            let points = (0..<28).map { step -> Vec3 in
                let a = Double(step) / 28 * 2 * .pi
                return Vec3(headX + radius * cos(a), 0.3 + t * vaseHeight, bedZ + radius * sin(a))
            }
            drawing.add(points, closed: true, width: layer == layers ? 1.1 : 0.6, opacity: layer == layers ? 1 : 0.35 + 0.4 * t)
        }
        // The frame: two uprights, the top bar, a lead screw.
        drawing.add([Vec3(-1, 0, 0), Vec3(-1, 2.3, 0), Vec3(1, 2.3, 0), Vec3(1, 0, 0)], width: 2.4, opacity: 0.95)
        drawing.add([Vec3(-0.88, 0.05, 0), Vec3(-0.88, 2.25, 0)], width: 0.9, opacity: 0.55, dash: [0.8, 0.8])
        // The gantry and the toolhead.
        drawing.add([Vec3(-1, gantryY, 0), Vec3(1, gantryY, 0)], width: 2, opacity: 0.95)
        let tip = 0.3 + vaseHeight + 0.02
        drawing.box(Vec3(headX - 0.15, gantryY - 0.3, -0.24), Vec3(headX + 0.15, gantryY + 0.08, 0.02),
                    width: 1.1, opacity: 0.95, fill: 0.45)
        drawing.add([Vec3(headX, gantryY - 0.3, bedZ * 0 - 0.1), Vec3(headX, tip, bedZ * 0 - 0.1)], width: 1.3, opacity: 1)
        // The spool on top and its filament.
        let spool = (0..<36).map { step -> Vec3 in
            let a = Double(step) / 36 * 2 * .pi
            return Vec3(0.35 * cos(a), 2.72 + 0.35 * sin(a), 0)
        }
        let hub = spool.map { Vec3($0.x * 0.35, 2.72 + ($0.y - 2.72) * 0.35, 0) }
        drawing.add(spool, closed: true, width: 1.4, opacity: 0.9, fill: 0.12)
        drawing.add(hub, closed: true, width: 1, opacity: 0.8)
        drawing.add([Vec3(0, 2.3, 0), Vec3(0, 2.72, 0)], width: 1, opacity: 0.7)
        drawing.add([Vec3(0.33, 2.62, 0), Vec3(headX + 0.05, gantryY + 0.08, -0.1)], width: 0.6, opacity: 0.55)

        let fit = drawing.fit(in: bounds.insetBy(dx: w * 0.12, dy: h * 0.1))
        drawing.draw(ctx, fit: fit, palette: palette, unit: u)
        nozzleGlow(ctx, at: fit(camera.project(Vec3(headX, tip, -0.1)).point), radius: 8 * u)
    }

    private mutating func hotend(_ ctx: GraphicsContext) {
        backdrop(ctx)
        blueprintGrid(ctx)
        let k = min(h / 100, w / 52)
        let top = (h - 100 * k) / 2
        let cx = w * random.range(0.4, 0.6)
        let fins = 6 + random.int(3)
        let bead = 2.8 * k
        let ink = palette.ink, light = palette.light
        func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> CGRect {
            CGRect(x: cx + x * k, y: top + y * k, width: width * k, height: height * k)
        }

        // Filament from above.
        var filament = Path()
        filament.addLines([CGPoint(x: cx, y: 0), CGPoint(x: cx, y: top + 8 * k)])
        ctx.stroke(filament, with: .color(palette.companionLight.color(0.8)), lineWidth: 1.7 * k)

        // The heatsink: a core and its fins.
        var heatsink = Path(roundedRect: rect(-4, 6, 8, 34), cornerRadius: 1.2 * k)
        let finPitch = 30.0 / Double(fins)
        for fin in 0..<fins {
            heatsink.addPath(Path(roundedRect: rect(-17, 8 + Double(fin) * finPitch, 34, finPitch * 0.55), cornerRadius: 1 * k))
        }
        ctx.fill(heatsink, with: .color(light.color(0.1)))
        glowStroke(ctx, heatsink, color: ink, width: 0.9 * u, opacity: 0.9)

        // Heat break, heater block, cartridge and thermistor.
        let heatBreak = Path(rect(-2.5, 40, 5, 6))
        ctx.stroke(heatBreak, with: .color(ink.color(0.8)), lineWidth: 0.8 * u)
        let block = Path(roundedRect: rect(-12, 46, 30, 14), cornerRadius: 1.4 * k)
        ctx.fill(block, with: .color(palette.base.color(0.4)))
        glowStroke(ctx, block, color: ink, width: 1.1 * u)
        let cartridge = rect(-8.6, 49.6, 6.8, 6.8)
        ctx.stroke(Path(ellipseIn: cartridge), with: .color(ink.color(0.9)), lineWidth: 0.9 * u)
        ctx.stroke(Path(ellipseIn: rect(9, 51.4, 3.2, 3.2)), with: .color(ink.color(0.9)), lineWidth: 0.8 * u)
        var wires = Path()
        for (index, start) in [CGPoint(x: cx - 5.2 * k, y: top + 53 * k), CGPoint(x: cx + 10.6 * k, y: top + 53 * k)].enumerated() {
            wires.move(to: start)
            let lift = Double(index) * 6 * k
            wires.addCurve(to: CGPoint(x: w + 2 * u, y: top + (30 - lift) * k),
                           control1: CGPoint(x: start.x + 18 * k, y: start.y + 10 * k),
                           control2: CGPoint(x: w - 20 * k, y: top + (34 - lift) * k))
        }
        ctx.stroke(wires, with: .color(light.color(0.45)), style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round))

        // The nozzle: a hex flat, then the cone.
        var nozzle = Path(rect(-6, 60, 12, 4))
        nozzle.move(to: CGPoint(x: cx - 5 * k, y: top + 64 * k))
        nozzle.addLine(to: CGPoint(x: cx + 5 * k, y: top + 64 * k))
        nozzle.addLine(to: CGPoint(x: cx + 1.4 * k, y: top + 71 * k))
        nozzle.addLine(to: CGPoint(x: cx - 1.4 * k, y: top + 71 * k))
        nozzle.closeSubpath()
        ctx.fill(nozzle, with: .color(palette.glow.color(0.35)))
        glowStroke(ctx, nozzle, color: ink, width: 1.1 * u)

        // The layers it has laid, and the one it's laying.
        let left = w * 0.06, right = w * 0.94
        let tipY = top + 71 * k
        var row = 0
        var y = tipY + 0.3 * k
        while y < h + bead {
            let cooling = min(1, Double(row) / 7)
            let end = row == 0 ? cx : right
            let capsule = Path(roundedRect: CGRect(x: left, y: y, width: max(0, end - left), height: bead), cornerRadius: bead / 2)
            if row == 0 {
                ctx.fill(capsule, with: .linearGradient(Gradient(colors: [light.color(0.4), palette.glow.color(0.9),
                                                                         ArtRGB(r: 1, g: 0.86, b: 0.6).color()]),
                                                        startPoint: CGPoint(x: left, y: y), endPoint: CGPoint(x: end, y: y)))
            } else {
                ctx.fill(capsule, with: .color(light.color(0.3 - 0.2 * cooling)))
            }
            ctx.stroke(capsule, with: .color(ink.color(0.85 - 0.5 * cooling)), lineWidth: 0.6 * u)
            y += bead * 1.06
            row += 1
        }
        nozzleGlow(ctx, at: CGPoint(x: cx, y: tipY + bead / 2), radius: 12 * u)
    }

    // MARK: - 3D modeling

    private mutating func wireframe(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let shape = random.int(3)
        let yaw = random.range(0, 2 * .pi), tilt = random.range(0.35, 1.0), roll = random.range(-0.4, 0.4)
        let view = Camera3D(yaw: 0, pitch: 0.38, distance: 5.5, center: Vec3(0, 0, 0))
        let scale = min(w, h) * (shape == 0 ? 0.3 : 0.34)
        let origin = CGPoint(x: w / 2, y: h * 0.46)
        func place(_ p: Vec3) -> (point: CGPoint, depth: Double) {
            let projected = view.project(p)
            return (CGPoint(x: origin.x + projected.point.x * scale, y: origin.y + projected.point.y * scale), projected.depth)
        }

        // The floor: a grid that fades into the distance.
        for line in -10...10 {
            let a = Double(line) * 0.55
            for (from, to) in [(Vec3(a, -1.55, -3), Vec3(a, -1.55, 9)), (Vec3(-6, -1.55, a + 3), Vec3(6, -1.55, a + 3))] {
                let steps = 12
                for step in 0..<steps {
                    let p = place(from.lerp(to, Double(step) / Double(steps)))
                    let q = place(from.lerp(to, Double(step + 1) / Double(steps)))
                    let fade = max(0, 1 - (p.depth + 3) / 11) * 0.22
                    var segment = Path()
                    segment.addLines([p.point, q.point])
                    ctx.stroke(segment, with: .color(palette.light.color(fade)), lineWidth: 0.5 * u)
                }
            }
        }
        // A soft light on the floor under the solid.
        let shadowCenter = place(Vec3(0, -1.55, 0)).point
        ctx.fill(Path(ellipseIn: CGRect(x: shadowCenter.x - 30 * u, y: shadowCenter.y - 7 * u, width: 60 * u, height: 14 * u)),
                 with: .radialGradient(Gradient(colors: [palette.glow.color(0.35), palette.glow.color(0)]),
                                       center: shadowCenter, startRadius: 0, endRadius: 30 * u))

        let mesh = Mesh3D.solid(shape)
        let turned = mesh.vertices.map { $0.rotated(yaw: yaw, pitch: tilt, roll: roll) }
        let placed = turned.map(place)
        let depths = placed.map(\.depth)
        let (near, far) = (depths.min() ?? -1, depths.max() ?? 1)
        for edge in mesh.edges {
            let a = placed[edge.0], b = placed[edge.1]
            let t = 1 - ((a.depth + b.depth) / 2 - near) / max(0.001, far - near)
            var segment = Path()
            segment.addLines([a.point, b.point])
            if t > 0.55 {
                ctx.stroke(segment, with: .color(palette.glow.color(0.12 * t)), lineWidth: 3.5 * u * t)
            }
            ctx.stroke(segment, with: .color(palette.ink.mix(palette.companionLight, 1 - t).color(0.14 + 0.86 * t * t)),
                       style: StrokeStyle(lineWidth: (0.4 + 0.9 * t) * u, lineCap: .round))
        }
        for vertex in placed where 1 - (vertex.depth - near) / max(0.001, far - near) > 0.7 {
            let r = 0.9 * u
            ctx.fill(Path(ellipseIn: CGRect(x: vertex.point.x - r, y: vertex.point.y - r, width: r * 2, height: r * 2)),
                     with: .color(palette.ink.color()))
        }
    }

    private mutating func terrain(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let columns = 16, rows = 12
        let camera = Camera3D(yaw: random.range(-0.4, 0.4), pitch: 0.52, distance: 4.4, center: Vec3(0, 0, 0))
        let offset = Vec3(random.range(0, 50), 0, random.range(0, 50))
        let relief = random.range(0.9, 1.3)
        var points: [[Vec3]] = []
        for row in 0...rows {
            var line: [Vec3] = []
            for col in 0...columns {
                let jitterX = col == 0 || col == columns ? 0 : (noise.cell(col, row, salt: 3) - 0.5) * 0.12
                let jitterZ = row == 0 || row == rows ? 0 : (noise.cell(col, row, salt: 4) - 0.5) * 0.12
                let x = -1.7 + 3.4 * Double(col) / Double(columns) + jitterX
                let z = -1.3 + 2.6 * Double(row) / Double(rows) + jitterZ
                let height = (noise.fbm(x * 1.1 + offset.x, z * 1.1 + offset.z) - 0.42) * relief
                line.append(Vec3(x, max(0, height), z))
            }
            points.append(line)
        }
        var triangles: [(Vec3, Vec3, Vec3)] = []
        for row in 0..<rows {
            for col in 0..<columns {
                let a = points[row][col], b = points[row][col + 1], c = points[row + 1][col], d = points[row + 1][col + 1]
                if (row + col).isMultiple(of: 2) {
                    triangles += [(a, b, d), (a, d, c)]
                } else {
                    triangles += [(a, b, c), (b, d, c)]
                }
            }
        }
        let projected = points.flatMap { $0 }.map { camera.project($0).point }
        let minX = projected.map(\.x).min() ?? -1, maxX = projected.map(\.x).max() ?? 1
        let minY = projected.map(\.y).min() ?? -1, maxY = projected.map(\.y).max() ?? 1
        let scale = max(w * 1.08 / (maxX - minX), h * 0.62 / (maxY - minY))
        let shift = CGPoint(x: w / 2 - (minX + maxX) / 2 * scale, y: h * 0.98 - maxY * scale)
        func screen(_ p: Vec3) -> CGPoint {
            let q = camera.project(p).point
            return CGPoint(x: q.x * scale + shift.x, y: q.y * scale + shift.y)
        }
        let light = Vec3(-0.45, 0.85, -0.35).normalized
        let sorted = triangles.sorted { camera.view($0.0 + $0.1 + $0.2).z > camera.view($1.0 + $1.1 + $1.2).z }
        for triangle in sorted {
            var normal = (triangle.1 - triangle.0).cross(triangle.2 - triangle.0).normalized
            if normal.y < 0 { normal = normal * -1 }
            let lambert = max(0, normal.dot(light))
            let height = (triangle.0.y + triangle.1.y + triangle.2.y) / 3
            let water = triangle.0.y == 0 && triangle.1.y == 0 && triangle.2.y == 0
            let tone: ArtRGB
            if water {
                tone = palette.deep2.mix(palette.companion, 0.35 + 0.15 * lambert)
            } else {
                tone = palette.deep.mix(palette.light, 0.12 + 0.78 * lambert).mix(palette.ink, min(1, max(0, (height - 0.32) * 2.2)))
            }
            var path = Path()
            path.addLines([screen(triangle.0), screen(triangle.1), screen(triangle.2)])
            path.closeSubpath()
            ctx.fill(path, with: .color(tone.color()))
            ctx.stroke(path, with: .color(palette.ink.color(water ? 0.06 : 0.14)), lineWidth: 0.35 * u)
        }
    }

    private mutating func surface(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let camera = Camera3D(yaw: random.range(-0.6, 0.6), pitch: random.range(0.45, 0.65), distance: 4.6, center: Vec3(0, 0, 0))
        let fx = random.range(1.4, 2.6), fz = random.range(1.2, 2.4)
        let (p1, p2, p3) = (random.range(0, 6.3), random.range(0, 6.3), random.range(0, 6.3))
        func height(_ x: Double, _ z: Double) -> Double {
            0.34 * sin(x * fx + p1) * cos(z * fz + p2) + 0.14 * sin((x + z) * 2.1 + p3)
        }
        let lines = 28, samples = 48
        let scale = min(w, h) * 0.46
        let origin = CGPoint(x: w / 2, y: h * 0.52)
        func screen(_ p: Vec3) -> (CGPoint, Double) {
            let q = camera.project(p)
            return (CGPoint(x: origin.x + q.point.x * scale * (w / min(w, h) > 1.4 ? 1.35 : 1), y: origin.y + q.point.y * scale), q.depth)
        }
        for direction in 0..<2 {
            for line in 0...lines {
                let a = -1.6 + 3.2 * Double(line) / Double(lines)
                var previous: (CGPoint, Double)?
                for sample in 0...samples {
                    let b = -1.6 + 3.2 * Double(sample) / Double(samples)
                    let (x, z) = direction == 0 ? (b, a) : (a, b)
                    let y = height(x, z)
                    let current = screen(Vec3(x, y, z))
                    if let previous {
                        let nearness = max(0, min(1, 1 - (current.1 + 1.6) / 3.2))
                        let lift = (y + 0.48) / 0.96
                        let tone = palette.companionLight.mix(palette.ink, lift)
                        var segment = Path()
                        segment.addLines([previous.0, current.0])
                        ctx.stroke(segment, with: .color(tone.color((direction == 0 ? 0.25 : 0.12) + 0.65 * nearness)),
                                   lineWidth: (direction == 0 ? 0.5 + 0.8 * nearness : 0.35 + 0.4 * nearness) * u)
                    }
                    previous = current
                }
            }
        }
    }

    // MARK: - Fantasy tabletop

    private mutating func dice(_ ctx: GraphicsContext) {
        backdrop(ctx)
        // Stars on the felt.
        var stars = Path()
        for index in 0..<60 {
            let x = noise.cell(index, 0, salt: 9) * w, y = noise.cell(index, 1, salt: 9) * h
            let r = (0.25 + noise.cell(index, 2, salt: 9) * 0.5) * u
            stars.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        ctx.fill(stars, with: .color(palette.ink.color(0.45)))

        var kinds = [0, 1, 2, 3]
        for index in kinds.indices.reversed() { kinds.swapAt(index, random.int(index + 1)) }
        if !kinds.prefix(3).contains(0) { kinds[0] = 0 }
        let count = 3 + random.int(2)
        let slot = w / Double(count)
        for index in 0..<count {
            let size = min(slot * 0.78, h * 0.5) * random.range(0.82, 1.08)
            let center = CGPoint(x: slot * (Double(index) + 0.5) + random.range(-0.1, 0.1) * slot,
                                 y: h * (0.5 + random.range(-0.14, 0.14)))
            let rotation = random.range(-0.45, 0.45)
            let faces = (random.int(6) + 1, random.int(6) + 1, random.int(6) + 1)
            // Its shadow on the felt.
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: 3 * u))
                layer.fill(Path(ellipseIn: CGRect(x: center.x - size * 0.42, y: center.y + size * 0.32,
                                                  width: size * 0.84, height: size * 0.2)),
                           with: .color(.black.opacity(0.45)))
            }
            var die = ctx
            die.translateBy(x: center.x, y: center.y)
            die.rotate(by: .radians(rotation))
            switch kinds[index] {
            case 0: drawD20(die, radius: size / 2)
            case 1: drawD6(die, radius: size / 2, faces: faces)
            case 2: drawD4(die, radius: size / 2)
            default: drawD8(die, radius: size / 2)
            }
        }
    }

    /// A face of a die, shaded by which way it leans: faces toward the upper left catch the light.
    private func dieFace(_ ctx: GraphicsContext, _ points: [CGPoint], emphasis: Double = 0) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        let cx = points.map(\.x).reduce(0, +) / Double(points.count)
        let cy = points.map(\.y).reduce(0, +) / Double(points.count)
        let lean = (cx == 0 && cy == 0) ? 1 : 0.5 + 0.5 * cos(atan2(cy, cx) + .pi * 0.75)
        let tone = palette.base.mix(.black, 0.25).mix(palette.light, min(1, 0.18 + 0.55 * lean + emphasis))
        ctx.fill(path, with: .color(tone.color()))
        ctx.stroke(path, with: .color(palette.ink.color(0.9)),
                   style: StrokeStyle(lineWidth: max(0.6, 0.7 * u), lineJoin: .round))
    }

    private func drawD20(_ ctx: GraphicsContext, radius r: Double) {
        func at(_ degrees: Double, _ length: Double) -> CGPoint {
            CGPoint(x: cos(degrees * .pi / 180) * length, y: sin(degrees * .pi / 180) * length)
        }
        let hex = (0..<6).map { at(-90 + Double($0) * 60, r) }
        let inner = [at(-90, r * 0.52), at(30, r * 0.52), at(150, r * 0.52)]
        let faces = [[inner[0], hex[0], hex[1]], [inner[0], hex[5], hex[0]], [inner[1], hex[1], hex[2]], [inner[1], hex[2], hex[3]],
                     [inner[2], hex[3], hex[4]], [inner[2], hex[4], hex[5]], [inner[0], inner[1], hex[1]],
                     [inner[1], inner[2], hex[3]], [inner[2], inner[0], hex[5]]]
        for face in faces { dieFace(ctx, face) }
        dieFace(ctx, inner, emphasis: 0.35)
        ctx.draw(Text(verbatim: "20").font(.system(size: r * 0.3, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.deep.color()),
                 at: CGPoint(x: 0, y: r * 0.03))
    }

    private func drawD6(_ ctx: GraphicsContext, radius r: Double, faces: (Int, Int, Int)) {
        let c = 0.866 * r
        let top = [CGPoint(x: 0, y: -r), CGPoint(x: c, y: -r / 2), CGPoint(x: 0, y: 0), CGPoint(x: -c, y: -r / 2)]
        let left = [CGPoint(x: -c, y: -r / 2), CGPoint(x: 0, y: 0), CGPoint(x: 0, y: r), CGPoint(x: -c, y: r / 2)]
        let right = [CGPoint(x: 0, y: 0), CGPoint(x: c, y: -r / 2), CGPoint(x: c, y: r / 2), CGPoint(x: 0, y: r)]
        dieFace(ctx, top, emphasis: 0.4)
        dieFace(ctx, left, emphasis: 0.05)
        dieFace(ctx, right, emphasis: -0.2)
        pips(ctx, faces.0, center: CGPoint(x: 0, y: -r / 2), e1: CGPoint(x: c, y: r / 2), e2: CGPoint(x: -c, y: r / 2))
        pips(ctx, faces.1, center: CGPoint(x: -c / 2, y: r / 4), e1: CGPoint(x: c, y: r / 2), e2: CGPoint(x: 0, y: r))
        pips(ctx, faces.2, center: CGPoint(x: c / 2, y: r / 4), e1: CGPoint(x: c, y: -r / 2), e2: CGPoint(x: 0, y: r))
    }

    /// A die face's pips, laid out on the face's own axes so they lie flat on it.
    private func pips(_ ctx: GraphicsContext, _ value: Int, center: CGPoint, e1: CGPoint, e2: CGPoint) {
        let layouts: [[(Double, Double)]] = [
            [(0, 0)], [(-0.25, -0.25), (0.25, 0.25)], [(-0.25, -0.25), (0, 0), (0.25, 0.25)],
            [(-0.25, -0.25), (0.25, -0.25), (-0.25, 0.25), (0.25, 0.25)],
            [(-0.25, -0.25), (0.25, -0.25), (0, 0), (-0.25, 0.25), (0.25, 0.25)],
            [(-0.25, -0.27), (-0.25, 0), (-0.25, 0.27), (0.25, -0.27), (0.25, 0), (0.25, 0.27)],
        ]
        var path = Path()
        for (a, b) in layouts[max(0, min(5, value - 1))] {
            let transform = CGAffineTransform(a: e1.x * 0.07, b: e1.y * 0.07, c: e2.x * 0.07, d: e2.y * 0.07,
                                              tx: center.x + a * e1.x + b * e2.x, ty: center.y + a * e1.y + b * e2.y)
            path.addPath(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)).applying(transform))
        }
        ctx.fill(path, with: .color(palette.deep.color()))
    }

    private func drawD4(_ ctx: GraphicsContext, radius r: Double) {
        let a = CGPoint(x: 0, y: -r), b = CGPoint(x: 0.92 * r, y: 0.6 * r), c = CGPoint(x: -0.92 * r, y: 0.6 * r)
        let apex = CGPoint(x: 0.08 * r, y: 0.12 * r)
        dieFace(ctx, [apex, a, b], emphasis: 0.1)
        dieFace(ctx, [apex, b, c], emphasis: -0.1)
        dieFace(ctx, [apex, c, a], emphasis: 0.3)
    }

    private func drawD8(_ ctx: GraphicsContext, radius r: Double) {
        let top = CGPoint(x: 0, y: -r), right = CGPoint(x: 0.78 * r, y: 0), bottom = CGPoint(x: 0, y: r), left = CGPoint(x: -0.78 * r, y: 0)
        let middle = CGPoint(x: 0.1 * r, y: -0.06 * r)
        dieFace(ctx, [middle, left, top], emphasis: 0.35)
        dieFace(ctx, [middle, top, right], emphasis: 0.05)
        dieFace(ctx, [middle, right, bottom], emphasis: -0.2)
        dieFace(ctx, [middle, bottom, left], emphasis: 0)
        ctx.draw(Text(verbatim: "8").font(.system(size: r * 0.3, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.deep.color()),
                 at: CGPoint(x: -0.2 * r, y: -0.3 * r))
    }

    private mutating func hexMap(_ ctx: GraphicsContext) {
        let p = palette
        ctx.fill(Path(bounds), with: .color(p.deep.color()))
        let radius = min(w, h) / random.range(7, 9.5)
        let offset = (random.range(0, 40), random.range(0, 40))
        let root3 = 3.0.squareRoot()
        let cols = Int(w / (1.5 * radius)) + 2, rows = Int(h / (root3 * radius)) + 2
        var towns: [CGPoint] = []
        // A map by lamplight: deep water, land rising from dark lowlands to pale peaks.
        let water = p.deep2.mix(p.companion, 0.22), plains = p.base.mix(.black, 0.42), forest = p.base.mix(.black, 0.58)
        let hills = p.base.mix(.black, 0.2), peaks = p.light.mix(p.base, 0.15)
        var marks = Path(), waves = Path()
        for col in -1...cols {
            for row in -1...rows {
                let center = CGPoint(x: Double(col) * 1.5 * radius,
                                     y: Double(row) * root3 * radius + (col.isOdd ? root3 * radius / 2 : 0))
                let n = noise.fbm(center.x / (radius * 5) + offset.0, center.y / (radius * 5) + offset.1)
                let tile = Path.polygon(center: center, radius: radius * 0.95, sides: 6, rotation: 0)
                let fill: ArtRGB
                switch n {
                case ..<0.43: fill = water
                case ..<0.51: fill = plains
                case ..<0.59: fill = forest
                case ..<0.65: fill = hills
                default: fill = peaks.mix(plains, 0.25)
                }
                ctx.fill(tile, with: .color(fill.color()))
                ctx.stroke(tile, with: .color(p.deep.color(0.8)), lineWidth: 0.6 * u)
                let s = radius * 0.22
                switch n {
                case ..<0.43:
                    for dy in [-0.18, 0.18] {
                        waves.move(to: CGPoint(x: center.x - s * 1.4, y: center.y + dy * radius))
                        waves.addCurve(to: CGPoint(x: center.x + s * 1.4, y: center.y + dy * radius),
                                       control1: CGPoint(x: center.x - s * 0.4, y: center.y + dy * radius - s * 0.7),
                                       control2: CGPoint(x: center.x + s * 0.4, y: center.y + dy * radius + s * 0.7))
                    }
                case 0.51..<0.59:
                    for (dx, dy) in [(-0.3, 0.12), (0.28, 0.18), (0, -0.2)] {
                        let base = CGPoint(x: center.x + dx * radius, y: center.y + dy * radius + s)
                        marks.addLines([CGPoint(x: base.x - s * 0.6, y: base.y), CGPoint(x: base.x, y: base.y - s * 1.5),
                                        CGPoint(x: base.x + s * 0.6, y: base.y)])
                        marks.closeSubpath()
                    }
                case 0.65...:
                    marks.addLines([CGPoint(x: center.x - s * 2.2, y: center.y + s), CGPoint(x: center.x - s * 0.6, y: center.y - s * 1.6),
                                    CGPoint(x: center.x + s * 0.4, y: center.y - s * 0.1), CGPoint(x: center.x + s * 1.1, y: center.y - s * 1),
                                    CGPoint(x: center.x + s * 2.2, y: center.y + s)])
                case 0.59..<0.65:
                    marks.move(to: CGPoint(x: center.x - s * 1.6, y: center.y + s * 0.6))
                    marks.addQuadCurve(to: CGPoint(x: center.x + s * 1.6, y: center.y + s * 0.6),
                                       control: CGPoint(x: center.x, y: center.y - s * 1.4))
                default:
                    if towns.count < 5, noise.cell(col, row, salt: 7) < 0.3,
                       bounds.insetBy(dx: radius, dy: radius).contains(center),
                       !towns.contains(where: { hypot($0.x - center.x, $0.y - center.y) < radius * 2.5 }) {
                        towns.append(center)
                    }
                }
            }
        }
        ctx.stroke(waves, with: .color(p.companionLight.color(0.4)), style: StrokeStyle(lineWidth: 0.6 * u, lineCap: .round))
        ctx.stroke(marks, with: .color(p.ink.color(0.62)), style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round, lineJoin: .round))
        let lamp = CGPoint(x: glowPoint.x * w, y: glowPoint.y * h)
        ctx.fill(Path(bounds), with: .radialGradient(Gradient(colors: [p.glow.color(0.22), p.glow.color(0)]),
                                                     center: lamp, startRadius: 0, endRadius: max(w, h) * 0.7))

        // A road between the towns, then the towns.
        let ordered = towns.sorted { $0.x < $1.x }
        if ordered.count > 1 {
            var road = Path()
            road.move(to: ordered[0])
            for (index, town) in ordered.enumerated().dropFirst() {
                let previous = ordered[index - 1]
                road.addQuadCurve(to: town, control: CGPoint(x: (previous.x + town.x) / 2, y: min(previous.y, town.y) - radius * 0.6))
            }
            ctx.stroke(road, with: .color(p.deep.color(0.9)),
                       style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round, dash: [0.1, 2.2 * u]))
        }
        for town in ordered {
            let r = radius * 0.24
            let disc = Path(ellipseIn: CGRect(x: town.x - r, y: town.y - r, width: r * 2, height: r * 2))
            ctx.fill(disc, with: .color(p.ink.color()))
            ctx.stroke(disc, with: .color(p.deep.color()), lineWidth: 0.9 * u)
            ctx.fill(Path(ellipseIn: CGRect(x: town.x - r * 0.35, y: town.y - r * 0.35, width: r * 0.7, height: r * 0.7)),
                     with: .color(p.base.color()))
        }

        // A compass rose and a double border.
        let rose = CGPoint(x: w - min(w, h) * 0.16, y: min(w, h) * 0.16)
        let length = min(w, h) * 0.1
        for quarter in 0..<4 {
            let a = Double(quarter) * .pi / 2 - .pi / 2
            let tip = CGPoint(x: rose.x + cos(a) * length, y: rose.y + sin(a) * length)
            let sideA = CGPoint(x: rose.x + cos(a + .pi / 2) * length * 0.22, y: rose.y + sin(a + .pi / 2) * length * 0.22)
            let sideB = CGPoint(x: rose.x + cos(a - .pi / 2) * length * 0.22, y: rose.y + sin(a - .pi / 2) * length * 0.22)
            var half = Path()
            half.addLines([rose, tip, sideA])
            half.closeSubpath()
            ctx.fill(half, with: .color(p.ink.color()))
            var other = Path()
            other.addLines([rose, tip, sideB])
            other.closeSubpath()
            ctx.fill(other, with: .color(p.deep.color()))
            ctx.stroke(other, with: .color(p.ink.color()), lineWidth: 0.4 * u)
        }
        ctx.stroke(Path(ellipseIn: CGRect(x: rose.x - length * 0.62, y: rose.y - length * 0.62, width: length * 1.24, height: length * 1.24)),
                   with: .color(p.ink.color(0.9)), lineWidth: 0.6 * u)
        ctx.stroke(Path(bounds.insetBy(dx: 2.5 * u, dy: 2.5 * u)), with: .color(p.ink.color(0.7)), lineWidth: 0.9 * u)
        ctx.stroke(Path(bounds.insetBy(dx: 4 * u, dy: 4 * u)), with: .color(p.ink.color(0.4)), lineWidth: 0.4 * u)
    }

    private mutating func runes(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let radius = min(w, h) * 0.42
        let center = CGPoint(x: w / 2, y: h / 2)
        let points = [5, 6, 7, 8][random.int(4)]
        let skip = points >= 7 ? 3 : 2
        let glyphs = 11 + random.int(5)
        let turn = random.range(0, 2 * .pi)
        let seed = recipe.seed

        func circle(_ path: inout Path, _ c: CGPoint, _ r: Double) {
            path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        }
        func seal(at c: CGPoint, radius r: Double, sides: Int, glyphCount: Int, seedOffset: UInt64) -> Path {
            var path = Path()
            circle(&path, c, r)
            circle(&path, c, r * 0.93)
            circle(&path, c, r * 0.66)
            circle(&path, c, r * 0.6)
            for tick in 0..<72 {
                let a = Double(tick) / 72 * 2 * .pi + turn
                let inner = r * (tick.isMultiple(of: 6) ? 0.9 : 0.93), outer = r * 0.96
                path.move(to: CGPoint(x: c.x + cos(a) * inner, y: c.y + sin(a) * inner))
                path.addLine(to: CGPoint(x: c.x + cos(a) * outer, y: c.y + sin(a) * outer))
            }
            let vertices = (0..<sides).map { i -> CGPoint in
                let a = Double(i) / Double(sides) * 2 * .pi + turn - .pi / 2
                return CGPoint(x: c.x + cos(a) * r * 0.6, y: c.y + sin(a) * r * 0.6)
            }
            for i in 0..<sides {
                path.move(to: vertices[i])
                path.addLine(to: vertices[(i + (sides >= 5 ? skip : 1)) % sides])
                circle(&path, vertices[i], r * 0.045)
            }
            circle(&path, c, r * 0.16)
            for index in 0..<glyphCount {
                let a = Double(index) / Double(glyphCount) * 2 * .pi + turn
                let at = CGPoint(x: c.x + cos(a) * r * 0.785, y: c.y + sin(a) * r * 0.785)
                path.addPath(Path.rune(seed: seed &+ seedOffset &+ UInt64(index) &* 104_729, height: r * 0.17)
                    .applying(CGAffineTransform(rotationAngle: a + .pi / 2).concatenating(CGAffineTransform(translationX: at.x, y: at.y))))
            }
            path.addPath(Path.rune(seed: seed &+ seedOffset &+ 7, height: r * 0.2)
                .applying(CGAffineTransform(translationX: c.x, y: c.y)))
            return path
        }

        var art = seal(at: center, radius: radius, sides: points, glyphCount: glyphs, seedOffset: 0)
        if w > h * 1.5 {
            let side = radius * 0.42
            for (index, direction) in [-1.0, 1.0].enumerated() {
                let c = CGPoint(x: center.x + direction * (radius + side * 1.9), y: center.y + side * 0.5)
                art.addPath(seal(at: c, radius: side, sides: 3, glyphCount: 6, seedOffset: UInt64(index + 1) &* 31))
                var tether = Path()
                tether.move(to: CGPoint(x: center.x + direction * radius, y: center.y))
                tether.addLine(to: CGPoint(x: c.x - direction * side, y: c.y))
                art.addPath(tether)
            }
        }
        ctx.drawLayer { layer in
            layer.addFilter(.blur(radius: 2.4 * u))
            layer.stroke(art, with: .color(palette.glow.color(0.9)), style: StrokeStyle(lineWidth: 2.2 * u, lineCap: .round))
        }
        ctx.stroke(art, with: .color(palette.ink.color()), style: StrokeStyle(lineWidth: 0.75 * u, lineCap: .round, lineJoin: .round))
    }

    // MARK: - Patterns

    private mutating func waves(_ ctx: GraphicsContext) {
        backdrop(ctx, vivid: true)
        let p = palette
        let sun = CGPoint(x: w * random.range(0.2, 0.8), y: h * random.range(0.14, 0.3))
        let sunRadius = min(w, h) * random.range(0.1, 0.15)
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - sunRadius, y: sun.y - sunRadius, width: sunRadius * 2, height: sunRadius * 2)),
                 with: .color(p.ink.color(0.85)))
        let layers = 6 + random.int(3)
        for layer in 0..<layers {
            let t = Double(layer) / Double(layers - 1)
            let baseline = h * (0.3 + 0.7 * t) - h * 0.04
            let amplitude = h * random.range(0.025, 0.06)
            let k1 = 2 * .pi / w * random.range(0.8, 2), k2 = 2 * .pi / w * random.range(2.2, 3.6)
            let (p1, p2) = (random.range(0, 6.3), random.range(0, 6.3))
            var path = Path()
            path.move(to: CGPoint(x: 0, y: h))
            for step in 0...60 {
                let x = w * Double(step) / 60
                path.addLine(to: CGPoint(x: x, y: baseline + amplitude * sin(k1 * x + p1) + amplitude * 0.45 * sin(k2 * x + p2)))
            }
            path.addLine(to: CGPoint(x: w, y: h))
            path.closeSubpath()
            let tone = p.light.mix(p.base, 0.2).mix(p.deep, t * 0.9)
            ctx.drawLayer { paper in
                paper.addFilter(.shadow(color: .black.opacity(0.32), radius: 3 * u, x: 0, y: -0.6 * u))
                paper.fill(path, with: .color(tone.color()))
            }
            ctx.stroke(path, with: .color(p.ink.color(0.18 * (1 - t) + 0.05)), lineWidth: 0.5 * u)
        }
    }

    private mutating func contours(_ ctx: GraphicsContext) {
        backdrop(ctx, vivid: true)
        ctx.fill(Path(bounds), with: .color(palette.deep.color(0.45)))
        let scale = random.range(2.2, 3.4) / min(w, h)
        let offset = (random.range(0, 50), random.range(0, 50))
        let noise = self.noise
        let grid = ScalarGrid(size: size, columns: gridColumns) { x, y in
            noise.fbm(x * scale + offset.0, y * scale + offset.1)
        }
        let levels = 16
        for level in 1..<levels {
            let value = 0.2 + 0.6 * Double(level) / Double(levels)
            let major = level.isMultiple(of: 4)
            let path = grid.contour(value)
            if major {
                glowStroke(ctx, path, color: palette.ink, width: 1.2 * u, opacity: 0.95, halo: palette.light)
            } else {
                ctx.stroke(path, with: .color(palette.light.color(0.55)), lineWidth: 0.55 * u)
            }
        }
        // Survey marks.
        var marks = Path()
        for index in 0..<4 {
            let x = (0.15 + 0.7 * noise.cell(index, 0, salt: 5)) * w, y = (0.15 + 0.7 * noise.cell(index, 1, salt: 5)) * h
            let s = 1.6 * u
            marks.addLines([CGPoint(x: x - s, y: y), CGPoint(x: x + s, y: y)])
            marks.addLines([CGPoint(x: x, y: y - s), CGPoint(x: x, y: y + s)])
        }
        ctx.stroke(marks, with: .color(palette.ink.color()), lineWidth: 0.6 * u)
    }

    private mutating func halftone(_ ctx: GraphicsContext) {
        backdrop(ctx)
        let pitch = min(w, h) / random.range(20, 28)
        let angle = random.range(0.3, 0.65)
        let focus = CGPoint(x: w * random.range(0.25, 0.75), y: h * random.range(0.25, 0.75))
        let reach = hypot(w, h) * random.range(0.45, 0.6)
        let offset = (random.range(0, 50), random.range(0, 50))
        let (cosA, sinA) = (cos(angle), sin(angle))
        let span = Int(hypot(w, h) / pitch / 2) + 2
        var buckets = Array(repeating: Path(), count: 6)
        for i in -span...span {
            for j in -span...span {
                let gx = Double(i) * pitch, gy = Double(j) * pitch
                let point = CGPoint(x: w / 2 + gx * cosA - gy * sinA, y: h / 2 + gx * sinA + gy * cosA)
                guard bounds.insetBy(dx: -pitch, dy: -pitch).contains(point) else { continue }
                let falloff = max(0, 1 - hypot(point.x - focus.x, point.y - focus.y) / reach)
                let grain = noise.fbm(point.x / (pitch * 6) + offset.0, point.y / (pitch * 6) + offset.1)
                let value = min(1, max(0, falloff * 0.8 + (grain - 0.5) * 0.9 + 0.1))
                guard value > 0.04 else { continue }
                let r = pitch * 0.5 * value.squareRoot()
                buckets[min(5, Int(value * 6))].addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
            }
        }
        for (index, bucket) in buckets.enumerated() {
            let t = Double(index) / 5
            ctx.fill(bucket, with: .color(palette.companionLight.mix(palette.ink, t).color(0.55 + 0.45 * t)))
        }
    }

    private mutating func truchet(_ ctx: GraphicsContext) {
        backdrop(ctx, vivid: true)
        let tile = min(w, h) / random.range(5.5, 8.5)
        let salt = random.int(1_000)
        let cols = Int(w / tile) + 1, rows = Int(h / tile) + 1
        let x0 = (w - Double(cols) * tile) / 2, y0 = (h - Double(rows) * tile) / 2
        var arcs = Path()
        for col in 0..<cols {
            for row in 0..<rows {
                let origin = CGPoint(x: x0 + Double(col) * tile, y: y0 + Double(row) * tile)
                let flip = noise.cell(col, row, salt: salt) < 0.5
                let corners = flip
                    ? [(CGPoint(x: origin.x, y: origin.y), 0.0), (CGPoint(x: origin.x + tile, y: origin.y + tile), Double.pi)]
                    : [(CGPoint(x: origin.x + tile, y: origin.y), Double.pi / 2), (CGPoint(x: origin.x, y: origin.y + tile), -Double.pi / 2)]
                for (corner, start) in corners {
                    arcs.move(to: CGPoint(x: corner.x + cos(start) * tile / 2, y: corner.y + sin(start) * tile / 2))
                    arcs.addArc(center: corner, radius: tile / 2, startAngle: .radians(start),
                                endAngle: .radians(start + .pi / 2), clockwise: false)
                }
            }
        }
        let width = tile * 0.2
        ctx.stroke(arcs.offsetBy(dx: 0, dy: 0.12 * width), with: .color(.black.opacity(0.28)),
                   style: StrokeStyle(lineWidth: width * 1.25, lineCap: .round))
        ctx.stroke(arcs, with: .color(palette.light.color()), style: StrokeStyle(lineWidth: width, lineCap: .round))
        ctx.stroke(arcs, with: .color(palette.ink.color(0.9)), style: StrokeStyle(lineWidth: width * 0.22, lineCap: .round))
    }

    /// Enough samples across for smooth contours without costing a card its frame.
    private var gridColumns: Int { min(140, max(40, Int(w / 3))) }
}

// MARK: - Color

/// A color as plain components, so the painter can mix tones itself.
fileprivate struct ArtRGB {
    var r: Double, g: Double, b: Double

    static let black = ArtRGB(r: 0, g: 0, b: 0)
    static let white = ArtRGB(r: 1, g: 1, b: 1)

    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    init(_ color: Color, in environment: EnvironmentValues) {
        let resolved = color.resolve(in: environment)
        self.init(r: Double(resolved.red), g: Double(resolved.green), b: Double(resolved.blue))
    }

    func mix(_ other: ArtRGB, _ t: Double) -> ArtRGB {
        let t = min(1, max(0, t))
        return ArtRGB(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t)
    }

    func color(_ opacity: Double = 1) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

/// The tones a recipe's color is drawn in.
fileprivate struct ArtPalette {
    let base: ArtRGB
    let companion: ArtRGB
    let deep: ArtRGB
    let deep2: ArtRGB
    let light: ArtRGB
    let ink: ArtRGB
    let glow: ArtRGB
    let companionLight: ArtRGB

    init(base: ArtRGB, companion: ArtRGB) {
        self.base = base
        self.companion = companion
        deep = base.mix(.black, 0.74)
        deep2 = companion.mix(.black, 0.8)
        light = base.mix(.white, 0.5)
        ink = base.mix(.white, 0.84)
        glow = base.mix(.white, 0.25)
        companionLight = companion.mix(.white, 0.45)
    }
}

// MARK: - Randomness

/// SplitMix64: small, fast and the same on every platform.
fileprivate struct ArtRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func nextBits() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<1.
    mutating func next() -> Double { Double(nextBits() >> 11) / Double(UInt64(1) << 53) }
    mutating func range(_ low: Double, _ high: Double) -> Double { low + (high - low) * next() }
    mutating func int(_ count: Int) -> Int { count > 0 ? Int(nextBits() % UInt64(count)) : 0 }
    mutating func chance(_ probability: Double) -> Bool { next() < probability }
}

/// Value noise and a per-cell hash, from positions, so what a cell draws never depends on how
/// many cells came before it.
fileprivate struct ArtNoise {
    let seed: UInt64

    /// 0..<1 for a lattice cell.
    func cell(_ x: Int, _ y: Int, salt: Int = 0) -> Double {
        var h = seed
        h ^= UInt64(bitPattern: Int64(x)) &* 0x9E37_79B9_7F4A_7C15
        h ^= UInt64(bitPattern: Int64(y)) &* 0xC2B2_AE3D_27D4_EB4F
        h ^= UInt64(bitPattern: Int64(salt)) &* 0x1656_67B1_9E37_79F9
        h = (h ^ (h >> 31)) &* 0xBF58_476D_1CE4_E5B9
        h = (h ^ (h >> 29)) &* 0x94D0_49BB_1331_11EB
        h ^= h >> 32
        return Double(h >> 11) / Double(UInt64(1) << 53)
    }

    func value(_ x: Double, _ y: Double) -> Double {
        let xf = x.rounded(.down), yf = y.rounded(.down)
        let xi = Int(xf), yi = Int(yf)
        let tx = x - xf, ty = y - yf
        let sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
        let top = cell(xi, yi) + (cell(xi + 1, yi) - cell(xi, yi)) * sx
        let bottom = cell(xi, yi + 1) + (cell(xi + 1, yi + 1) - cell(xi, yi + 1)) * sx
        return top + (bottom - top) * sy
    }

    /// Four octaves, 0…1, centered on 0.5.
    func fbm(_ x: Double, _ y: Double) -> Double {
        var sum = 0.0, amplitude = 0.5, frequency = 1.0, total = 0.0
        for _ in 0..<4 {
            sum += value(x * frequency, y * frequency) * amplitude
            total += amplitude
            amplitude *= 0.5
            frequency *= 2.03
        }
        return sum / total
    }
}

// MARK: - Contours

/// A field sampled on a grid, and its contour lines by marching squares.
fileprivate struct ScalarGrid {
    let columns: Int
    let rows: Int
    let cell: CGSize
    private let values: [Double]

    init(size: CGSize, columns: Int, _ field: (Double, Double) -> Double) {
        self.columns = columns
        rows = max(2, Int((Double(columns) * size.height / size.width).rounded()))
        cell = CGSize(width: size.width / Double(columns), height: size.height / Double(rows))
        var values: [Double] = []
        values.reserveCapacity((columns + 1) * (rows + 1))
        for j in 0...rows {
            for i in 0...columns {
                values.append(field(Double(i) * cell.width, Double(j) * cell.height))
            }
        }
        self.values = values
    }

    private func value(_ i: Int, _ j: Int) -> Double { values[j * (columns + 1) + i] }

    func contour(_ level: Double) -> Path {
        var path = Path()
        for j in 0..<rows {
            for i in 0..<columns {
                let a = value(i, j), b = value(i + 1, j), c = value(i + 1, j + 1), d = value(i, j + 1)
                let index = (a > level ? 8 : 0) | (b > level ? 4 : 0) | (c > level ? 2 : 0) | (d > level ? 1 : 0)
                guard index != 0, index != 15 else { continue }
                let x = Double(i) * cell.width, y = Double(j) * cell.height
                func lerp(_ v1: Double, _ v2: Double) -> Double { v1 == v2 ? 0.5 : (level - v1) / (v2 - v1) }
                let top = CGPoint(x: x + cell.width * lerp(a, b), y: y)
                let right = CGPoint(x: x + cell.width, y: y + cell.height * lerp(b, c))
                let bottom = CGPoint(x: x + cell.width * lerp(d, c), y: y + cell.height)
                let left = CGPoint(x: x, y: y + cell.height * lerp(a, d))
                let centerAbove = (a + b + c + d) / 4 > level
                func line(_ p: CGPoint, _ q: CGPoint) { path.move(to: p); path.addLine(to: q) }
                switch index {
                case 1, 14: line(left, bottom)
                case 2, 13: line(bottom, right)
                case 3, 12: line(left, right)
                case 4, 11: line(top, right)
                case 6, 9: line(top, bottom)
                case 7, 8: line(left, top)
                case 5:
                    if centerAbove { line(left, top); line(bottom, right) } else { line(top, right); line(left, bottom) }
                case 10:
                    if centerAbove { line(top, right); line(left, bottom) } else { line(left, top); line(bottom, right) }
                default: break
                }
            }
        }
        return path
    }
}

// MARK: - 3D

fileprivate struct Vec3 {
    var x: Double, y: Double, z: Double

    init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    static func + (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x + b.x, a.y + b.y, a.z + b.z) }
    static func - (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x - b.x, a.y - b.y, a.z - b.z) }
    static func * (a: Vec3, s: Double) -> Vec3 { Vec3(a.x * s, a.y * s, a.z * s) }

    func dot(_ o: Vec3) -> Double { x * o.x + y * o.y + z * o.z }
    func cross(_ o: Vec3) -> Vec3 { Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x) }
    var length: Double { dot(self).squareRoot() }
    var normalized: Vec3 { length > 0 ? self * (1 / length) : self }
    func lerp(_ o: Vec3, _ t: Double) -> Vec3 { self + (o - self) * t }

    /// Turned about Y (yaw), then X (pitch), then Z (roll).
    func rotated(yaw: Double, pitch: Double, roll: Double = 0) -> Vec3 {
        let x1 = x * cos(yaw) + z * sin(yaw), z1 = -x * sin(yaw) + z * cos(yaw)
        let y2 = y * cos(pitch) - z1 * sin(pitch), z2 = y * sin(pitch) + z1 * cos(pitch)
        return Vec3(x1 * cos(roll) - y2 * sin(roll), x1 * sin(roll) + y2 * cos(roll), z2)
    }
}

/// A camera looking down +z at `center`, turned by yaw and pitch, with perspective.
fileprivate struct Camera3D {
    var yaw: Double
    var pitch: Double
    var distance: Double
    var center: Vec3

    func view(_ p: Vec3) -> Vec3 { (p - center).rotated(yaw: yaw, pitch: pitch) }

    /// The point on screen (y down, before fitting) and its depth (larger is farther).
    func project(_ p: Vec3) -> (point: CGPoint, depth: Double) {
        let v = view(p)
        let s = distance / max(0.2, distance + v.z)
        return (CGPoint(x: v.x * s, y: -v.y * s), v.z)
    }
}

/// Line art in 3D: polylines with widths, opacities and fills, projected and fitted to a rect.
fileprivate struct LineArt3D {
    struct Stroke {
        var points: [Vec3]
        var closed: Bool
        var width: Double
        var opacity: Double
        var fill: Double?
        var dash: [Double]?
    }

    let camera: Camera3D
    private(set) var strokes: [Stroke] = []
    private var corners: [Vec3] = []

    init(camera: Camera3D) { self.camera = camera }

    mutating func add(_ points: [Vec3], closed: Bool = false, width: Double, opacity: Double, fill: Double? = nil,
                      dash: [Double]? = nil) {
        strokes.append(Stroke(points: points, closed: closed, width: width, opacity: opacity, fill: fill, dash: dash))
    }

    /// A box's twelve edges; with `fill`, its top and front faces lightly filled.
    mutating func box(_ low: Vec3, _ high: Vec3, width: Double, opacity: Double, fill: Double? = nil, corners: Bool = false) {
        let b = [Vec3(low.x, low.y, low.z), Vec3(high.x, low.y, low.z), Vec3(high.x, low.y, high.z), Vec3(low.x, low.y, high.z)]
        let t = b.map { Vec3($0.x, high.y, $0.z) }
        if let fill {
            add([t[0], t[1], t[2], t[3]], closed: true, width: 0, opacity: 0, fill: fill)
            add([b[0], b[1], t[1], t[0]], closed: true, width: 0, opacity: 0, fill: fill * 0.7)
        }
        add(b, closed: true, width: width, opacity: opacity)
        add(t, closed: true, width: width, opacity: opacity)
        for index in 0..<4 { add([b[index], t[index]], width: width, opacity: opacity) }
        if corners { self.corners += b + t }
    }

    /// Scales and centers everything drawn into `rect`.
    func fit(in rect: CGRect) -> (CGPoint) -> CGPoint {
        let points = strokes.flatMap(\.points).map { camera.project($0).point }
        let minX = points.map(\.x).min() ?? 0, maxX = points.map(\.x).max() ?? 1
        let minY = points.map(\.y).min() ?? 0, maxY = points.map(\.y).max() ?? 1
        let scale = min(rect.width / max(0.001, maxX - minX), rect.height / max(0.001, maxY - minY))
        let dx = rect.midX - (minX + maxX) / 2 * scale, dy = rect.midY - (minY + maxY) / 2 * scale
        return { CGPoint(x: $0.x * scale + dx, y: $0.y * scale + dy) }
    }

    func draw(_ ctx: GraphicsContext, fit: (CGPoint) -> CGPoint, palette: ArtPalette, unit u: Double) {
        for stroke in strokes {
            var path = Path()
            path.addLines(stroke.points.map { fit(camera.project($0).point) })
            if stroke.closed { path.closeSubpath() }
            if let fill = stroke.fill {
                ctx.fill(path, with: .color(palette.light.color(fill)))
            }
            guard stroke.width > 0 else { continue }
            if stroke.width >= 1.4 {
                ctx.stroke(path, with: .color(palette.glow.color(0.14 * stroke.opacity)),
                           style: StrokeStyle(lineWidth: stroke.width * u * 3.5, lineCap: .round, lineJoin: .round))
            }
            ctx.stroke(path, with: .color(palette.ink.color(stroke.opacity)),
                       style: StrokeStyle(lineWidth: stroke.width * u, lineCap: .round, lineJoin: .round,
                                          dash: stroke.dash.map { $0.map { $0 * u * 3 } } ?? []))
        }
        var blocks = Path()
        for corner in corners {
            let p = fit(camera.project(corner).point)
            blocks.addRect(CGRect(x: p.x - 1.4 * u, y: p.y - 1.4 * u, width: 2.8 * u, height: 2.8 * u))
        }
        ctx.fill(blocks, with: .color(palette.ink.color()))
    }
}

/// Solids for the wireframe motif: a torus, a globe, a geodesic sphere.
fileprivate struct Mesh3D {
    var vertices: [Vec3]
    var edges: [(Int, Int)]

    static func solid(_ kind: Int) -> Mesh3D {
        switch kind {
        case 0: torus()
        case 1: globe()
        default: geodesic()
        }
    }

    static func torus(major: Double = 1.05, minor: Double = 0.42, around: Int = 30, tube: Int = 14) -> Mesh3D {
        var mesh = Mesh3D(vertices: [], edges: [])
        for i in 0..<around {
            for j in 0..<tube {
                let u = Double(i) / Double(around) * 2 * .pi, v = Double(j) / Double(tube) * 2 * .pi
                mesh.vertices.append(Vec3((major + minor * cos(v)) * cos(u), minor * sin(v), (major + minor * cos(v)) * sin(u)))
                let index = i * tube + j
                mesh.edges.append((index, ((i + 1) % around) * tube + j))
                mesh.edges.append((index, i * tube + (j + 1) % tube))
            }
        }
        return mesh
    }

    static func globe(latitudes: Int = 10, longitudes: Int = 20) -> Mesh3D {
        var mesh = Mesh3D(vertices: [], edges: [])
        for lat in 1..<latitudes {
            for lon in 0..<longitudes {
                let theta = Double(lat) / Double(latitudes) * .pi, phi = Double(lon) / Double(longitudes) * 2 * .pi
                mesh.vertices.append(Vec3(sin(theta) * cos(phi) * 1.25, cos(theta) * 1.25, sin(theta) * sin(phi) * 1.25))
                let index = (lat - 1) * longitudes + lon
                mesh.edges.append((index, (lat - 1) * longitudes + (lon + 1) % longitudes))
                if lat < latitudes - 1 { mesh.edges.append((index, lat * longitudes + lon)) }
            }
        }
        let north = mesh.vertices.count, south = north + 1
        mesh.vertices += [Vec3(0, 1.25, 0), Vec3(0, -1.25, 0)]
        for lon in 0..<longitudes {
            mesh.edges.append((north, lon))
            mesh.edges.append((south, (latitudes - 2) * longitudes + lon))
        }
        return mesh
    }

    static func geodesic() -> Mesh3D {
        let t = (1 + 5.0.squareRoot()) / 2
        var vertices = [Vec3(-1, t, 0), Vec3(1, t, 0), Vec3(-1, -t, 0), Vec3(1, -t, 0), Vec3(0, -1, t), Vec3(0, 1, t),
                        Vec3(0, -1, -t), Vec3(0, 1, -t), Vec3(t, 0, -1), Vec3(t, 0, 1), Vec3(-t, 0, -1), Vec3(-t, 0, 1)]
            .map { $0.normalized * 1.25 }
        let faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6),
                     (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10),
                     (8, 6, 7), (9, 8, 1)]
        var midpoints: [Int: Int] = [:]
        func midpoint(_ a: Int, _ b: Int) -> Int {
            let key = min(a, b) * 1_000 + max(a, b)
            if let index = midpoints[key] { return index }
            vertices.append((vertices[a] + vertices[b]).normalized * 1.25)
            midpoints[key] = vertices.count - 1
            return vertices.count - 1
        }
        var edges: Set<Int> = []
        func edge(_ a: Int, _ b: Int) { edges.insert(min(a, b) * 1_000 + max(a, b)) }
        for (a, b, c) in faces {
            let ab = midpoint(a, b), bc = midpoint(b, c), ca = midpoint(c, a)
            for (p, q, r) in [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)] {
                edge(p, q); edge(q, r); edge(r, p)
            }
        }
        return Mesh3D(vertices: vertices, edges: edges.sorted().map { ($0 / 1_000, $0 % 1_000) })
    }
}

// MARK: - Paths

fileprivate extension Path {
    static func polygon(center: CGPoint, radius: Double, sides: Int, rotation: Double) -> Path {
        var path = Path()
        for index in 0..<sides {
            let a = rotation + Double(index) / Double(sides) * 2 * .pi
            let point = CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// Parallel lines at 45° across `rect`, rising or falling.
    static func hatch(_ rect: CGRect, spacing: Double, rising: Bool) -> Path {
        var path = Path()
        var d = -rect.height
        while d < rect.width {
            if rising {
                path.move(to: CGPoint(x: rect.minX + d, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX + d + rect.height, y: rect.minY))
            } else {
                path.move(to: CGPoint(x: rect.minX + d, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.minX + d + rect.height, y: rect.maxY))
            }
            d += spacing
        }
        return path
    }

    /// A rune of our own, centered on the origin: a stem and two or three strokes between the
    /// points of a 3 × 4 lattice, picked by the seed.
    static func rune(seed: UInt64, height: Double) -> Path {
        var random = ArtRandom(seed: seed)
        let width = height * 0.6
        func point(_ column: Int, _ row: Int) -> CGPoint {
            CGPoint(x: (Double(column) / 2 - 0.5) * width, y: (Double(row) / 3 - 0.5) * height)
        }
        var path = Path()
        let stem = random.chance(0.55) ? 1 : random.int(2) * 2
        path.move(to: point(stem, 0))
        path.addLine(to: point(stem, 3))
        for _ in 0..<(2 + random.int(2)) {
            let row = random.int(4)
            var column = random.int(3)
            if column == stem { column = (stem + 1 + random.int(2)) % 3 }
            let toRow = max(0, min(3, row + random.int(3) - 1))
            path.move(to: point(stem, row))
            path.addLine(to: point(column, toRow))
        }
        if random.chance(0.3) {
            let c = point(stem, 1 + random.int(2))
            let r = width * 0.14
            path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        }
        return path
    }
}

private extension Int {
    var isOdd: Bool { self & 1 == 1 }
}
