// SPDX-License-Identifier: AGPL-3.0-only
import ImageIO
import SwiftUI

/// The Thingforge mark, printed (forge `docs/research/printed-icon.md`, technique c). Built from
/// the icon's own Icon Composer layers, each with a job: the anvil is printed bead by bead
/// behind the hot end; the glow is the hot tip's light, following the nozzle; the reflection
/// and the spark arrive with the strike, the spark bursting from 0.2× through 1.15× to 1×. It
/// comes to rest on the real artwork, the layer lines gone: the four layers as the icon stacks
/// them, so its last frame is the app icon without its background (forge `tools/icons/motion.py`
/// checks that at build time). Ending as `.tile`, the icon's background arrives behind it.
///
/// The layers and the toolpath come from forge's `design/brand/icon/export/motion/`, copied into
/// this package's `Resources/PrintedMark/`. They're Thingforge's brand, not covered by the
/// project's licenses (forge D-23).
///
/// It plays once when it appears, at the motion policy's speed (`\.forgeMotion`); with motion
/// reduced it fades in, finished. `progress` shows one moment of it and holds still. VoiceOver
/// reads "Thingforge"; where a title beside it says so, hide it with `.accessibilityHidden(true)`.
/// Frame it square: `PrintedMark().frame(width: 120, height: 120)`.
public struct PrintedMark: View {
    private let knobs: PrintKnobs
    private let progress: Double?

    @Environment(\.forgeMotion) private var motion
    @State private var start: Date?
    @State private var finished = false
    @State private var shown = false

    /// - Parameters:
    ///   - knobs: How it prints. `.mark` strikes the spark at the end; `endsAs` picks the bare
    ///     mark or the icon's tile; a layer height other than 12 slices the anvil again.
    ///   - progress: Nil plays once. A fraction from 0 to 1 shows that moment, finale included.
    public init(_ knobs: PrintKnobs = .mark, progress: Double? = nil) {
        self.knobs = knobs
        self.progress = progress
    }

    private var timeline: PrintTimeline { PrintTimeline(knobs, tile: knobs.endsAs == .tile) }

    public var body: some View {
        Group {
            if let progress {
                frame(at: min(max(progress, 0), 1) * timeline.total)
            } else if motion.reduced || motion.speed <= 0 {
                frame(at: timeline.total)
                    .opacity(shown || motion.speed <= 0 ? 1 : 0)
                    .onAppear {
                        withAnimation(.forge(duration: Tokens.Motion.Duration.standard)) { shown = true }
                    }
            } else if finished {
                frame(at: timeline.total)
            } else {
                TimelineView(.animation(paused: start == nil)) { context in
                    frame(at: start.map { max(0, context.date.timeIntervalSince($0)) * motion.speed } ?? 0)
                }
                .onAppear { if start == nil { start = .now } }
                .task(id: start) {
                    guard start != nil else { return }
                    try? await Task.sleep(for: .seconds(motion.duration(timeline.total)))
                    if !Task.isCancelled { finished = true }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(Text(String(localized: "Thingforge", bundle: .module,
                                        comment: "The printed mark: what VoiceOver reads for the app's icon")))
        .accessibilityAddTraits(.isImage)
    }

    private func frame(at time: Double) -> some View {
        PrintedMarkFrame(artwork: .shared, toolpath: PrintedMarkArtwork.shared.toolpath(layerHeight: knobs.layerHeight),
                         walk: PrintedMarkArtwork.shared.walk(layerHeight: knobs.layerHeight, order: knobs.order),
                         outline: knobs.technique == .outline ? PrintedMarkArtwork.shared.outline : nil,
                         knobs: knobs, moment: timeline.moment(at: time))
    }
}

/// The icon's layers and its toolpath, loaded once from the package's resources.
final class PrintedMarkArtwork: Sendable {
    static let shared = PrintedMarkArtwork()

    /// The canvas the layers and the toolpath share.
    static let canvas = 1024.0
    /// The icon's corner radius as a share of its side, for the tile (iOS rounds the real icon).
    static let cornerRadius = 0.2237

    let glow: CGImage?
    let anvil: CGImage?
    let reflection: CGImage?
    let spark: CGImage?
    let background: CGImage?
    /// The build-time toolpath (forge `tools/icons/motion.py`).
    let toolpath: PrintToolpath?
    private let mask: AlphaMask?

    /// The package's resources, where the layers and the toolpath are.
    static let resources = Bundle.module

    init(bundle: Bundle = resources) {
        func image(_ name: String) -> CGImage? {
            guard let url = bundle.url(forResource: "\(name)-512", withExtension: "png"),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
        glow = image("glow")
        anvil = image("anvil")
        reflection = image("reflection")
        spark = image("spark")
        background = image("background")
        toolpath = bundle.url(forResource: "toolpath", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(PrintToolpath.self, from: $0) }
        mask = anvil.flatMap(AlphaMask.init)
    }

    /// The toolpath for a layer height in 1024ths: the build-time one at its own height, the
    /// anvil sliced again at any other (and kept).
    @MainActor func toolpath(layerHeight: Double) -> PrintToolpath? {
        if let toolpath, toolpath.layerHeight == layerHeight { return toolpath }
        if let cached = Self.sliced[layerHeight] { return cached }
        guard let mask else { return toolpath }
        let sliced = PrintToolpath(slicing: mask, pixelsPerPoint: Double(mask.width) / Self.canvas, layerHeight: layerHeight)
        Self.sliced[layerHeight] = sliced
        return sliced ?? toolpath
    }

    /// The anvil's outline, for the Outline technique, traced once.
    @MainActor var outline: Path? {
        if let outline = Self.traced { return outline }
        guard let mask else { return nil }
        let outline = mask.outline(pixelsPerPoint: Double(mask.width) / Self.canvas)
        Self.traced = outline
        return outline
    }

    /// The walk along a toolpath in an order, made once per layer height and order.
    @MainActor func walk(layerHeight: Double, order: PrintKnobs.Order) -> PrintWalk? {
        let key = "\(layerHeight)-\(order.rawValue)"
        if let cached = Self.walks[key] { return cached }
        guard let toolpath = toolpath(layerHeight: layerHeight) else { return nil }
        let walk = PrintWalk(toolpath, order: order)
        Self.walks[key] = walk
        return walk
    }

    @MainActor private static var walks: [String: PrintWalk] = [:]
    @MainActor private static var sliced: [Double: PrintToolpath] = [:]
    @MainActor private static var traced: Path?
}

/// One frame of the printed mark, on the icon's 1024 canvas scaled to the view.
private struct PrintedMarkFrame: View {
    let artwork: PrintedMarkArtwork
    let toolpath: PrintToolpath?
    let walk: PrintWalk?
    let outline: Path?
    let knobs: PrintKnobs
    let moment: PrintMoment

    /// The glow's size and strength as the hot tip's light, before it comes home.
    private static let tipGlowScale = 0.4
    private static let tipGlowOpacity = 0.85

    var body: some View {
        let state = walk?.state(at: moment.progress)
        let beads = walk.flatMap { walk in state.map { PrintDrawing.beads(walk, $0, knobs: knobs, afterglow: moment.afterglow) } } ?? []
        Canvas { context, size in
            let side = PrintedMarkArtwork.canvas
            let full = CGRect(x: 0, y: 0, width: side, height: side)
            let scale = size.width / side
            var canvas = context
            canvas.scaleBy(x: scale, y: scale)
            let origin = toolpath?.sparkOrigin ?? CGPoint(x: side * 0.64, y: side * 0.42)
            let nozzle = moment.done ? origin : (knobs.technique == .outline ? outlineEnd : nil) ?? state?.nozzle ?? origin
            // The light, the reflection and an unstruck spark come home with the strike, or as the
            // hot end lifts when there's no finale.
            let home = moment.done ? 1 : knobs.finale ? moment.strike : moment.lifted

            if moment.tile > 0, let background = artwork.background {
                var tile = canvas
                tile.opacity = moment.tile
                tile.clip(to: Path(roundedRect: full, cornerRadius: side * PrintedMarkArtwork.cornerRadius, style: .continuous))
                tile.draw(Image(decorative: background, scale: 1), in: full)
            }

            if let glow = artwork.glow {
                var light = canvas
                let center = CGPoint(x: nozzle.x + (origin.x - nozzle.x) * home, y: nozzle.y + (origin.y - nozzle.y) * home)
                let grow = Self.tipGlowScale + (1 - Self.tipGlowScale) * home
                // The tip's light arrives with the hot end, and comes home in full.
                light.opacity = (Self.tipGlowOpacity + (1 - Self.tipGlowOpacity) * home) * (moment.printing ? 1 - moment.lift : 1)
                light.translateBy(x: center.x, y: center.y)
                light.scaleBy(x: grow, y: grow)
                light.translateBy(x: -origin.x, y: -origin.y)
                light.draw(Image(decorative: glow, scale: 1), in: full)
            }

            if let anvil = artwork.anvil {
                let image = Image(decorative: anvil, scale: 1)
                switch knobs.technique {
                case .reveal:
                    canvas.drawLayer { layer in
                        if moment.settle < 1 { layer.clip(to: PrintDrawing.clip(beads, lineWidth: knobs.lineWidth, settle: moment.settle)) }
                        layer.draw(image, in: full)
                        var shading = layer
                        shading.blendMode = .sourceAtop
                        PrintDrawing.shade(shading, beads, knobs: knobs, lines: 1 - moment.settle)
                    }
                case .beads, .perspective:
                    var filament = canvas
                    let (depth, fit) = PrintDrawing.perspective(knobs, canvas: full.size, settle: moment.settle)
                    filament.opacity = 1 - moment.settle
                    filament.concatenate(fit)
                    PrintDrawing.filament(filament, beads, knobs: knobs, depth: depth, settle: moment.settle)
                    var finished = canvas
                    finished.opacity = moment.settle
                    finished.draw(image, in: full)
                case .outline:
                    if let outline, let toolpath {
                        let drawn = min(1, moment.progress / 0.85)
                        var pen = canvas
                        pen.opacity = 1 - moment.settle
                        let style = StrokeStyle(lineWidth: toolpath.layerHeight * knobs.lineWidth, lineCap: .round, lineJoin: .round)
                        pen.stroke(outline.trimmedPath(from: 0, to: drawn), with: .color(knobs.filament), style: style)
                        pen.stroke(outline.trimmedPath(from: max(0, drawn - 0.04), to: drawn), with: .color(knobs.hot), style: style)
                    }
                    var filled = canvas
                    filled.opacity = max(moment.settle, min(1, max(0, (moment.progress - 0.85) / 0.15)))
                    filled.draw(image, in: full)
                }
            }

            if let reflection = artwork.reflection {
                var warm = canvas
                warm.opacity = home
                warm.draw(Image(decorative: reflection, scale: 1), in: full)
            }

            if let spark = artwork.spark {
                var burst = canvas
                let grow = knobs.finale && !moment.done ? moment.sparkScale : 1
                burst.opacity = moment.done ? 1 : knobs.finale ? moment.sparkOpacity : home
                burst.translateBy(x: origin.x, y: origin.y)
                burst.scaleBy(x: grow, y: grow)
                burst.translateBy(x: -origin.x, y: -origin.y)
                burst.draw(Image(decorative: spark, scale: 1), in: full)
            }

            if knobs.showsNozzle, !moment.done {
                let (_, fit) = PrintDrawing.perspective(knobs, canvas: full.size, settle: moment.settle)
                let tip = knobs.technique == .outline ? nozzle : nozzle.applying(fit)
                PrintDrawing.hotEnd(context, tip: CGPoint(x: tip.x * scale, y: tip.y * scale),
                                    unit: PrintDrawing.hotEndUnit(for: size), hot: knobs.hot, lift: moment.lift)
            }
        }
    }

    private var outlineEnd: CGPoint? {
        guard let outline, moment.progress > 0 else { return nil }
        return outline.trimmedPath(from: 0, to: min(1, moment.progress / 0.85)).currentPoint
    }
}
