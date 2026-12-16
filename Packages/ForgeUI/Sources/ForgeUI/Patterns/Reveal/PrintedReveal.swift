// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

public extension View {
    /// Prints this view in, as if a 3D printer were printing it (forge `docs/research/printed-icon.md`):
    /// bead by bead from the bottom up behind a small steel hot end, the newest layers hot and
    /// cooling, the layer lines settling into the view at the end.
    ///
    /// The view is drawn once to find its shape (the toolpath is sliced from its pixels when it
    /// appears and whenever its size or the layer height changes), so it should hold still while
    /// it prints: give it an `.id` when its content changes, to print the new content. Views
    /// that UIKit draws (lists, text fields) don't draw offscreen; use text, symbols, images
    /// and shapes.
    ///
    /// - Parameters:
    ///   - knobs: How it prints; `.text` suits words.
    ///   - progress: Nil plays the reveal once, at the motion policy's speed (`\.forgeMotion`).
    ///     A fraction from 0 to 1 shows that moment of it, finale included, and holds still:
    ///     for scrubbing, a still that invites an action, and snapshots.
    ///
    /// With motion reduced the view fades in, finished. VoiceOver reads the view itself, and
    /// nothing changes for it while it plays.
    func printedReveal(_ knobs: PrintKnobs = .standard, progress: Double? = nil) -> some View {
        PrintedReveal(subject: self, knobs: knobs, progress: progress)
    }
}

/// What a subject is sliced into, kept while its size and layer height stay the same.
private struct PreparedSubject {
    struct Key: Equatable {
        var size: CGSize
        var layerHeight: Double
        var outline: Bool
    }

    let key: Key
    let toolpath: PrintToolpath
    let byLayer: PrintWalk
    let byObject: PrintWalk
    let outline: Path?

    func walk(_ order: PrintKnobs.Order) -> PrintWalk { order == .byObject ? byObject : byLayer }
}

private struct PrintedReveal<Subject: View>: View {
    let subject: Subject
    let knobs: PrintKnobs
    let progress: Double?

    @Environment(\.forgeMotion) private var motion
    @Environment(\.self) private var environment
    @Environment(\.displayScale) private var displayScale
    @State private var size: CGSize = .zero
    @State private var prepared: PreparedSubject?
    @State private var start: Date?
    @State private var finished = false
    @State private var shown = false

    private var timeline: PrintTimeline { PrintTimeline(knobs) }

    private var key: PreparedSubject.Key {
        PreparedSubject.Key(size: size, layerHeight: knobs.layerHeight, outline: knobs.technique == .outline)
    }

    var body: some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
                size = newSize
                prepare()
            }
            .onChange(of: key) { prepare() }
            .accessibilityRepresentation { subject }
    }

    @ViewBuilder private var content: some View {
        if let progress {
            frame(at: min(max(progress, 0), 1) * timeline.total)
        } else if motion.reduced || motion.speed <= 0 {
            // A fade at most, and none when our animations finish at once.
            subject
                .opacity(shown || motion.speed <= 0 ? 1 : 0)
                .onAppear {
                    withAnimation(.forge(duration: Tokens.Motion.Duration.standard)) { shown = true }
                }
        } else if finished {
            subject
        } else {
            TimelineView(.animation(paused: start == nil)) { context in
                frame(at: start.map { max(0, context.date.timeIntervalSince($0)) * motion.speed } ?? 0)
            }
            .task(id: start) {
                guard start != nil else { return }
                try? await Task.sleep(for: .seconds(motion.duration(timeline.total)))
                if !Task.isCancelled { finished = true }
            }
        }
    }

    private func frame(at time: Double) -> some View {
        PrintedFrame(subject: subject, prepared: prepared, knobs: knobs, moment: timeline.moment(at: time))
    }

    /// Draws the subject offscreen, at most 768 px on its longer side, and slices its pixels.
    private func prepare() {
        guard size.width >= 1, size.height >= 1, prepared?.key != key else { return }
        let longer = max(size.width, size.height)
        let scale = min(max(displayScale, 1), max(1, 768 / longer))
        let renderer = ImageRenderer(content: subject
            .environment(\.self, environment)
            .frame(width: size.width, height: size.height))
        renderer.scale = scale
        guard let image = renderer.cgImage, let mask = AlphaMask(image),
              let toolpath = PrintToolpath(slicing: mask, pixelsPerPoint: scale,
                                           layerHeight: max(0.5, knobs.layerHeight / 1024 * longer))
        else { return }
        prepared = PreparedSubject(key: key, toolpath: toolpath,
                                   byLayer: PrintWalk(toolpath, order: .byLayer),
                                   byObject: PrintWalk(toolpath, order: .byObject),
                                   outline: key.outline ? mask.outline(pixelsPerPoint: scale) : nil)
        if start == nil { start = .now }
    }
}

/// One frame of a subject's reveal: the subject (seen through the beads, or after them) with
/// the layer lines, the heat, the hot end and the spark over it.
private struct PrintedFrame<Subject: View>: View {
    let subject: Subject
    let prepared: PreparedSubject?
    let knobs: PrintKnobs
    let moment: PrintMoment

    var body: some View {
        if moment.done {
            subject
        } else if let prepared {
            printing(prepared)
        } else {
            // Not sliced yet: nothing is printed, but the subject keeps its place.
            subject.hidden()
        }
    }

    @ViewBuilder private func printing(_ prepared: PreparedSubject) -> some View {
        let walk = prepared.walk(knobs.order)
        let state = walk.state(at: moment.progress)
        let beads = PrintDrawing.beads(walk, state, knobs: knobs, afterglow: moment.afterglow)
        let canvas = prepared.toolpath.canvas
        Group {
            switch knobs.technique {
            case .reveal:
                subject
                    .mask {
                        if moment.settle < 1 {
                            Canvas { context, size in
                                context.scaleBy(x: size.width / canvas.width, y: size.height / canvas.height)
                                context.fill(PrintDrawing.clip(beads, lineWidth: knobs.lineWidth, settle: moment.settle),
                                             with: .color(.black))
                            }
                        } else {
                            Rectangle()
                        }
                    }
                    .overlay {
                        Canvas { context, size in
                            context.scaleBy(x: size.width / canvas.width, y: size.height / canvas.height)
                            PrintDrawing.shade(context, beads, knobs: knobs, lines: 1 - moment.settle)
                        }
                        .mask { subject }
                    }
            case .beads, .perspective:
                subject
                    .opacity(moment.settle)
                    .background {
                        Canvas { context, size in
                            let (depth, fit) = PrintDrawing.perspective(knobs, canvas: canvas, settle: moment.settle)
                            context.scaleBy(x: size.width / canvas.width, y: size.height / canvas.height)
                            context.concatenate(fit)
                            PrintDrawing.filament(context, beads, knobs: knobs, depth: depth, settle: moment.settle)
                        }
                        .opacity(1 - moment.settle)
                    }
            case .outline:
                subject
                    .opacity(max(moment.settle, Self.fill(moment.progress)))
                    .background {
                        Canvas { context, size in
                            context.scaleBy(x: size.width / canvas.width, y: size.height / canvas.height)
                            Self.drawOutline(context, prepared, knobs: knobs, progress: moment.progress)
                        }
                        .opacity(1 - moment.settle)
                    }
            }
        }
        .overlay {
            effects(prepared, state: state)
        }
    }

    /// The hot end and the spark, in a canvas reaching past the subject so neither is clipped.
    private func effects(_ prepared: PreparedSubject, state: PrintState) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let margin = PrintDrawing.margin(for: size)
            let canvas = prepared.toolpath.canvas
            Canvas { context, _ in
                let unit = PrintDrawing.hotEndUnit(for: size)
                let (_, fit) = PrintDrawing.perspective(knobs, canvas: canvas, settle: moment.settle)
                var point = knobs.technique == .outline
                    ? Self.outlineEnd(prepared, progress: moment.progress) ?? state.nozzle
                    : state.nozzle.applying(fit)
                point = CGPoint(x: margin + point.x * size.width / canvas.width,
                                y: margin + point.y * size.height / canvas.height)
                if knobs.finale {
                    PrintDrawing.spark(context, at: point, radius: unit * 18, scale: moment.sparkScale,
                                       opacity: moment.sparkOpacity * (1 - moment.rebound), hot: knobs.hot)
                }
                if knobs.showsNozzle {
                    PrintDrawing.hotEnd(context, tip: point, unit: unit, hot: knobs.hot, lift: moment.lift)
                }
            }
            .frame(width: size.width + margin * 2, height: size.height + margin * 2)
            .offset(x: -margin, y: -margin)
        }
        .allowsHitTesting(false)
    }

    /// The outline is drawn in the first 85% of the print, then the subject fills in.
    private static func fill(_ progress: Double) -> Double { min(1, max(0, (progress - 0.85) / 0.15)) }

    private static func drawOutline(_ context: GraphicsContext, _ prepared: PreparedSubject, knobs: PrintKnobs, progress: Double) {
        guard let outline = prepared.outline else { return }
        let drawn = min(1, progress / 0.85)
        let width = max(1, prepared.toolpath.layerHeight * knobs.lineWidth)
        let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        context.stroke(outline.trimmedPath(from: 0, to: drawn), with: .color(knobs.filament), style: style)
        context.stroke(outline.trimmedPath(from: max(0, drawn - 0.04), to: drawn), with: .color(knobs.hot), style: style)
    }

    private static func outlineEnd(_ prepared: PreparedSubject, progress: Double) -> CGPoint? {
        guard let outline = prepared.outline, progress > 0 else { return nil }
        return outline.trimmedPath(from: 0, to: min(1, progress / 0.85)).currentPoint
    }
}
