// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The printed reveal's clock, in seconds at 1×: the print, then the finale (the strike and the
/// spark's rebound), while the layer lines settle into the subject and the hot end lifts away;
/// for the mark ending as a tile, the tile last.
struct PrintTimeline: Sendable, Equatable {
    let duration: Double
    let easing: PrintKnobs.Easing
    let finale: Bool
    let tile: Bool

    init(_ knobs: PrintKnobs, tile: Bool = false) {
        duration = max(0.1, knobs.duration)
        easing = knobs.easing
        finale = knobs.finale
        self.tile = tile
    }

    /// The spark arriving: 0.2× to 1.15×, the light and the glow coming home.
    static let strike = Tokens.Motion.Duration.standard
    /// The spark settling from 1.15× to 1×.
    static let rebound = Tokens.Motion.Duration.standard
    /// The seams closing and the layer lines fading into the subject.
    static let settle = Tokens.Motion.Duration.quick
    /// The hot end rising out of the way.
    static let lift = Tokens.Motion.Duration.standard
    /// The hot end dropping into place as the first bead starts.
    static let approach = Tokens.Motion.Duration.quick
    /// The background tile arriving behind the mark.
    static let tileFade = Tokens.Motion.Duration.slow

    private var settleStart: Double { duration + (finale ? Self.strike / 2 : 0) }
    private var finaleEnd: Double { duration + (finale ? Self.strike + Self.rebound : 0) }
    private var tileStart: Double { max(finaleEnd, settleStart + Self.settle, duration + Self.lift) }

    /// From the first bead to rest.
    var total: Double { tileStart + (tile ? Self.tileFade : 0) }

    func moment(at time: Double) -> PrintMoment {
        let decelerate = PrintKnobs.Easing.decelerate, standard = PrintKnobs.Easing.standard
        let strike = decelerate((time - duration) / Self.strike)
        let rebound = standard((time - duration - Self.strike) / Self.rebound)
        return PrintMoment(
            progress: easing(time / duration),
            printing: time < duration,
            lift: time < duration ? 1 - decelerate(time / Self.approach) : standard((time - duration) / Self.lift),
            strike: finale ? strike : 0,
            rebound: finale ? rebound : 0,
            sparkScale: time < duration + Self.strike ? 0.2 + 0.95 * strike : 1.15 - 0.15 * rebound,
            sparkOpacity: finale ? min(1, strike * 2) : 0,
            settle: standard((time - settleStart) / Self.settle),
            tile: tile ? standard((time - tileStart) / Self.tileFade) : 0,
            done: time >= total)
    }
}

/// A frame of the reveal.
struct PrintMoment: Sendable, Equatable {
    /// The print's eased fraction, 0 to 1.
    var progress: Double
    var printing: Bool
    /// The hot end away from the print, 0 to 1: dropping in as the first bead starts, rising
    /// away after the last.
    var lift: Double
    /// The finale's strike, 0 to 1; stays 0 without a finale.
    var strike: Double
    /// The spark settling after the strike, 0 to 1.
    var rebound: Double
    var sparkScale: Double
    var sparkOpacity: Double
    /// The layer lines settling into the subject, 0 to 1.
    var settle: Double
    /// The tile arriving behind the mark, 0 to 1.
    var tile: Double
    var done: Bool

    /// The hot end lifting away once the print is over; 0 while it prints.
    var lifted: Double { printing ? 0 : lift }

    /// The heat left in the newest layers once the print is over: it cools with the strike or
    /// as the lines settle.
    var afterglow: Double { printing ? 1 : 1 - max(strike, settle) }
}

/// Where a printed reveal is: what `progress` shows, and what a call site can wait for.
public enum PrintedRevealPhase: String, Sendable, CaseIterable {
    /// Beads going down behind the hot end.
    case printing
    /// The spark striking, the layer lines closing and the hot end lifting away.
    case finishing
    /// At rest: the subject itself.
    case done
}

public extension PrintKnobs {
    /// Seconds from the first bead to rest at 1×, the finale included: the motion policy's
    /// `duration(_:)` gives the time it takes. `tile` is `PrintedMark` ending as a tile.
    func totalDuration(endsAsTile tile: Bool = false) -> Double {
        PrintTimeline(self, tile: tile).total
    }

    /// The phase at `progress` (0 to 1 of `totalDuration`), as `progress:` would show it.
    func phase(at progress: Double, endsAsTile tile: Bool = false) -> PrintedRevealPhase {
        let timeline = PrintTimeline(self, tile: tile)
        let time = min(max(progress, 0), 1) * timeline.total
        if time >= timeline.total { return .done }
        return time < timeline.duration ? .printing : .finishing
    }

    /// How far the print itself has got at `progress`, 0 to 1, after easing: the share of the
    /// toolpath laid.
    func printed(at progress: Double, endsAsTile tile: Bool = false) -> Double {
        let timeline = PrintTimeline(self, tile: tile)
        return timeline.moment(at: min(max(progress, 0), 1) * timeline.total).progress
    }
}

/// A laid bead, in toolpath coordinates.
struct LaidBead {
    let rect: CGRect
    let heat: Double
    let isCurrent: Bool
}

/// Drawing the print into a `GraphicsContext` already scaled to toolpath coordinates.
enum PrintDrawing {
    /// The beads laid so far, with their heat: the newest layers of the part being printed glow
    /// and cool over `knobs.cooling` layers.
    static func beads(_ walk: PrintWalk, _ state: PrintState, knobs: PrintKnobs, afterglow: Double) -> [LaidBead] {
        var beads: [LaidBead] = []
        beads.reserveCapacity(state.complete + 1)
        func heat(_ move: PrintMove) -> Double {
            guard let current = state.current, move.part == current.part else { return 0 }
            let age = Double(current.layer - move.layer)
            let fresh = knobs.cooling <= 0 ? (age == 0 ? 1 : 0) : max(0, 1 - age / knobs.cooling)
            return fresh * afterglow
        }
        for index in 0..<state.complete {
            let move = walk.moves[index]
            beads.append(LaidBead(rect: rect(move, to: move.segment.to), heat: heat(move), isCurrent: false))
        }
        if let partial = state.partial, let current = state.current {
            beads.append(LaidBead(rect: rect(current, to: partial), heat: heat(current), isCurrent: true))
        }
        return beads
    }

    static func rect(_ move: PrintMove, to end: Double) -> CGRect {
        CGRect(x: min(move.segment.from, end), y: move.top, width: abs(end - move.segment.from), height: move.bottom - move.top)
    }

    /// A bead's shape: `lineWidth` of its layer, round at the ends; as `settle` goes to 1 the
    /// seams close and the corners square off, so the beads join into the subject.
    static func bead(_ rect: CGRect, lineWidth: Double, settle: Double) -> CGRect {
        rect.insetBy(dx: 0, dy: rect.height * (1 - lineWidth) / 2 * (1 - settle))
    }

    static func clip(_ beads: [LaidBead], lineWidth: Double, settle: Double) -> Path {
        var path = Path()
        for laid in beads where laid.rect.width > 0 {
            let shape = bead(laid.rect, lineWidth: lineWidth, settle: settle)
            let radius = shape.height / 2 * (1 - settle)
            path.addRoundedRect(in: shape, cornerSize: CGSize(width: radius, height: radius))
        }
        return path
    }

    /// The layer lines over the subject (a crest of light on each bead, a shadow in each seam)
    /// and the heat of the newest layers, with the hot line along the bead being laid. Draw it
    /// over the subject's own pixels only (`.sourceAtop`, or masked by the subject).
    static func shade(_ context: GraphicsContext, _ beads: [LaidBead], knobs: PrintKnobs, lines: Double) {
        for laid in beads where laid.rect.width > 0 {
            let r = laid.rect
            let band = r.height * 0.2
            if lines > 0 {
                context.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: band)),
                             with: .color(.white.opacity(0.18 * lines)))
                context.fill(Path(CGRect(x: r.minX, y: r.maxY - band, width: r.width, height: band)),
                             with: .color(.black.opacity(0.22 * lines)))
            }
            guard laid.heat > 0 else { continue }
            context.fill(Path(r), with: .color(knobs.hot.opacity(0.75 * laid.heat)))
            if laid.isCurrent {
                context.fill(Path(CGRect(x: r.minX, y: r.midY - band / 2, width: r.width, height: band)),
                             with: .color(Color(Tokens.Brand.emberLine).opacity(laid.heat)))
            }
        }
    }

    /// Filament only: each bead a rounded bar lit from above in `knobs.filament`, the newest hot;
    /// with `depth`, the beads are prisms seen from above and their top faces show, receding
    /// up and to the right.
    static func filament(_ context: GraphicsContext, _ beads: [LaidBead], knobs: PrintKnobs, depth: Double, settle: Double) {
        let light = knobs.filament.mix(with: .white, by: 0.55), dark = knobs.filament.mix(with: .black, by: 0.45)
        let dx = depth * 0.55, dy = depth * 0.45
        for laid in beads where laid.rect.width > 0 {
            let shape = bead(laid.rect, lineWidth: knobs.lineWidth, settle: settle)
            if depth > 0 {
                var lid = Path()
                lid.move(to: CGPoint(x: shape.minX, y: shape.minY))
                lid.addLine(to: CGPoint(x: shape.maxX, y: shape.minY))
                lid.addLine(to: CGPoint(x: shape.maxX + dx, y: shape.minY - dy))
                lid.addLine(to: CGPoint(x: shape.minX + dx, y: shape.minY - dy))
                lid.closeSubpath()
                context.fill(lid, with: .color(knobs.filament.mix(with: .white, by: 0.3)))
                if laid.heat > 0 { context.fill(lid, with: .color(knobs.hot.opacity(0.6 * laid.heat))) }
            }
            let radius = shape.height / 2 * (1 - settle)
            let face = Path(roundedRect: shape, cornerSize: CGSize(width: radius, height: radius))
            context.fill(face, with: .linearGradient(Gradient(colors: [light, knobs.filament, dark]),
                                                     startPoint: CGPoint(x: 0, y: shape.minY),
                                                     endPoint: CGPoint(x: 0, y: shape.maxY)))
            if laid.heat > 0 { context.fill(face, with: .color(knobs.hot.opacity(0.8 * laid.heat))) }
        }
    }

    /// The depth of the Perspective technique's prisms for a canvas, and the transform that fits
    /// them in it: the top faces reach up and to the right, so the print shrinks a little. As
    /// the print settles it flattens to the front view, where the subject takes over.
    static func perspective(_ knobs: PrintKnobs, canvas: CGSize, settle: Double) -> (depth: Double, fit: CGAffineTransform) {
        guard knobs.technique == .perspective, knobs.perspective > 0, settle < 1 else { return (0, .identity) }
        let depth = knobs.perspective * 0.12 * max(canvas.width, canvas.height) * (1 - settle)
        let dx = depth * 0.55, dy = depth * 0.45
        let scale = min(canvas.width / (canvas.width + dx), canvas.height / (canvas.height + dy))
        return (depth, CGAffineTransform(translationX: 0, y: dy * scale).scaledBy(x: scale, y: scale))
    }

    /// The size of the hot end for a subject drawn at `size`: about 8 pt wide over a 120 pt mark.
    static func hotEndUnit(for size: CGSize) -> Double {
        max(0.2, min(max(size.width, size.height) / 256, min(size.width, size.height) / 90, 1))
    }

    /// The space the hot end and a spark need around the subject, so they're never clipped.
    static func margin(for size: CGSize) -> Double { hotEndUnit(for: size) * 44 }

    /// A small hot end of our own, in neutral steel, its tip at `tip` (view points): a finned heat
    /// sink, the heater block and the nozzle, the tip glowing. `lift` raises it away and fades it.
    static func hotEnd(_ context: GraphicsContext, tip: CGPoint, unit u: Double, hot: Color, lift: Double) {
        guard lift < 1 else { return }
        var context = context
        context.opacity = 1 - lift
        let tip = CGPoint(x: tip.x, y: tip.y - lift * 16 * u)
        let steel = Color(Tokens.Brand.tertiary)
        let light = steel.mix(with: .white, by: 0.5), dark = steel.mix(with: .black, by: 0.35)
        let across = Gradient(colors: [dark, light, steel, dark])

        // The glow the tip throws on the bead.
        var glow = context
        glow.addFilter(.blur(radius: 3 * u))
        glow.fill(Path(ellipseIn: CGRect(x: tip.x - 7 * u, y: tip.y - 3 * u, width: 14 * u, height: 6 * u)),
                  with: .color(hot.opacity(0.55)))

        let nozzleTop = tip.y - 6 * u
        var nozzle = Path()
        nozzle.move(to: CGPoint(x: tip.x - 4 * u, y: nozzleTop))
        nozzle.addLine(to: CGPoint(x: tip.x + 4 * u, y: nozzleTop))
        nozzle.addLine(to: CGPoint(x: tip.x + 1.2 * u, y: tip.y))
        nozzle.addLine(to: CGPoint(x: tip.x - 1.2 * u, y: tip.y))
        nozzle.closeSubpath()
        context.fill(nozzle, with: .linearGradient(across, startPoint: CGPoint(x: tip.x - 4 * u, y: 0),
                                                   endPoint: CGPoint(x: tip.x + 4 * u, y: 0)))

        let block = CGRect(x: tip.x - 8.5 * u, y: nozzleTop - 12 * u, width: 17 * u, height: 12 * u)
        context.fill(Path(roundedRect: block, cornerRadius: 1.5 * u),
                     with: .linearGradient(Gradient(colors: [light, steel, dark]),
                                           startPoint: CGPoint(x: 0, y: block.minY), endPoint: CGPoint(x: 0, y: block.maxY)))
        context.fill(Path(ellipseIn: CGRect(x: block.maxX - 4.5 * u, y: block.midY - 1.5 * u, width: 3 * u, height: 3 * u)),
                     with: .color(dark))

        let throat = CGRect(x: tip.x - 2 * u, y: block.minY - 4 * u, width: 4 * u, height: 4 * u)
        context.fill(Path(throat), with: .linearGradient(across, startPoint: CGPoint(x: throat.minX, y: 0),
                                                         endPoint: CGPoint(x: throat.maxX, y: 0)))
        for fin in 0..<4 {
            let rect = CGRect(x: tip.x - 6.5 * u, y: throat.minY - Double(fin + 1) * 3.2 * u, width: 13 * u, height: 1.8 * u)
            context.fill(Path(roundedRect: rect, cornerRadius: 0.6 * u),
                         with: .linearGradient(across, startPoint: CGPoint(x: rect.minX, y: 0), endPoint: CGPoint(x: rect.maxX, y: 0)))
        }

        context.fill(Path(ellipseIn: CGRect(x: tip.x - 1.6 * u, y: tip.y - 0.8 * u, width: 3.2 * u, height: 1.6 * u)),
                     with: .color(Color(Tokens.Brand.emberGlow)))
    }

    /// A small spark of our own, for subjects other than the mark: eight rays from a white-hot
    /// core, `radius` long at a scale of 1.
    static func spark(_ context: GraphicsContext, at center: CGPoint, radius: Double, scale: Double, opacity: Double, hot: Color) {
        guard opacity > 0, scale > 0 else { return }
        var context = context
        context.opacity = opacity
        let r = radius * scale
        var rays = Path()
        for index in 0..<8 {
            let angle = Double(index) * .pi / 4 - .pi / 2
            let length = index.isMultiple(of: 2) ? r : r * 0.55
            let side = angle + .pi / 2, width = r * 0.09
            rays.move(to: CGPoint(x: center.x + cos(side) * width, y: center.y + sin(side) * width))
            rays.addLine(to: CGPoint(x: center.x + cos(angle) * length, y: center.y + sin(angle) * length))
            rays.addLine(to: CGPoint(x: center.x - cos(side) * width, y: center.y - sin(side) * width))
            rays.closeSubpath()
        }
        context.fill(rays, with: .radialGradient(Gradient(colors: [Color(Tokens.Brand.emberLine), Color(Tokens.Brand.emberGlow), hot]),
                                                 center: center, startRadius: 0, endRadius: r))
        var core = context
        core.addFilter(.blur(radius: r * 0.12))
        core.fill(Path(ellipseIn: CGRect(x: center.x - r * 0.22, y: center.y - r * 0.22, width: r * 0.44, height: r * 0.44)),
                  with: .color(Color(Tokens.Brand.emberLine)))
    }
}
