// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Printing in: Thingforge's own loading look for collections and tables, a custom alternative
/// to Apple's `.redacted(reason: .placeholder)` (`docs/conventions/ui.md` rule 47,
/// `docs/ui/components.md`). While something loads, its place prints itself in, layer by layer
/// from the bottom like a 3D print. Each layer is laid as a bead in alternating directions
/// behind a small steel hot end; the newest layers glow in the tint and cool to steel,
/// as in the printed icon (forge `docs/research/printed-icon.md`). When the print reaches the
/// top it holds, then starts again until the content arrives.
///
/// How it's built: `Canvas` drawings of the layers on a `TimelineView(.animation)` clock, read
/// to VoiceOver as one "Loading" element. Why: it says the app is making something, where the
/// system's still gray says only that something is coming. It keeps what Apple's placeholder
/// gives: the item's place and size, and the still placeholder with Reduce Motion.
///
/// Use it for an image or tile whose content has no shape yet; use `.printingPlaceholder(isLoading:)`
/// on a row, card or chart, which prints the content's own placeholder shapes.
///
/// It reads `\.forgeMotion`: the speed scales the print, and with motion reduced (or a speed
/// of 0) it's a still placeholder in the system's placeholder fill. `progress` freezes it at a
/// fraction, for a load whose progress is known, and for snapshots.
public struct PrintingPlaceholder<S: Shape>: View {
    private let shape: S
    private let layers: Int
    private let progress: Double?

    /// - Parameters:
    ///   - shape: The outline that prints, such as `.rect(cornerRadius: Tokens.Radius.m)`.
    ///   - layers: How many layers make the print; more makes thinner layers. At least 2.
    ///   - progress: A fraction from 0 to 1 to show instead of the animation.
    public init(in shape: S, layers: Int = PrintedLayers.standardCount, progress: Double? = nil) {
        self.shape = shape
        self.layers = max(2, layers)
        self.progress = progress
    }

    public var body: some View {
        PrintClock(progress: progress) { phase in
            Canvas { context, size in
                guard let phase else {
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .style(.fill.tertiary))
                    return
                }
                let print = PrintedLayers(count: layers, size: size, phase: phase)
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .style(.fill.quaternary))
                print.drawBeads(in: context, settled: .style(Tokens.Brand.tertiary.opacity(0.32)), heat: 0.85)
                print.drawHotEnd(in: context)
            }
        }
        .clipShape(shape)
        .accessibilityElement()
        .accessibilityLabel(PrintedLayers.loadingLabel)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

public extension View {
    /// Printing in, our own loading look (rule 47): while `isLoading`, shows this view's
    /// placeholder shapes printing in layer by layer over the outline `shape`, then fades the
    /// content in when it arrives. Lay the view out with sample content while it loads, so the
    /// placeholder has its shape and nothing moves when the real content replaces it (rule 22).
    ///
    /// It's built on Apple's placeholder: the shapes are what `.redacted(reason: .placeholder)`
    /// draws, revealed by the print's `Canvas` layers as masks, so it adds the print to Apple's
    /// default without replacing its layout. With motion reduced it's the system's still
    /// placeholder. `progress` freezes the print at a fraction, as `PrintingPlaceholder` does.
    func printingPlaceholder<S: Shape>(isLoading: Bool, in shape: S, layers: Int = PrintedLayers.standardCount,
                                       progress: Double? = nil) -> some View {
        modifier(PrintingPlaceholderModifier(isLoading: isLoading, shape: shape, layers: max(2, layers), progress: progress))
    }

    /// `printingPlaceholder(isLoading:in:)` over a rounded rectangle with the radius of a thumbnail.
    func printingPlaceholder(isLoading: Bool, layers: Int = PrintedLayers.standardCount, progress: Double? = nil) -> some View {
        printingPlaceholder(isLoading: isLoading, in: .rect(cornerRadius: Tokens.Radius.m), layers: layers, progress: progress)
    }
}

private struct PrintingPlaceholderModifier<S: Shape>: ViewModifier {
    let isLoading: Bool
    let shape: S
    let layers: Int
    let progress: Double?

    func body(content: Content) -> some View {
        content
            .opacity(isLoading ? 0 : 1)
            .accessibilityHidden(isLoading)
            .overlay {
                if isLoading {
                    PrintedContent(content: content, shape: shape, layers: layers, progress: progress)
                        .transition(.opacity)
                }
            }
            .paced(.forge(duration: Tokens.Motion.Duration.standard), value: isLoading)
    }
}

/// The content's own placeholder shapes, printed: a faint copy shows the layout from the start,
/// the print fills the outline under it, and the shapes appear as the layers reach them, in
/// steel, the newest in the tint. Redaction leaves shapes' own fills (a photo, a gradient tile) in
/// color, so the copies are drawn without it and tinted.
private struct PrintedContent<Content: View, S: Shape>: View {
    let content: Content
    let shape: S
    let layers: Int
    let progress: Double?
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        PrintClock(progress: progress) { phase in
            if let phase {
                ZStack {
                    shapes.opacity(0.25)
                    Canvas { context, size in
                        PrintedLayers(count: layers, size: size, phase: phase)
                            .drawBeads(in: context, settled: .style(Tokens.Brand.tertiary.opacity(0.14)), heat: 0.4)
                    }
                    .clipShape(shape)
                    shapes.colorMultiply(Color(Tokens.Brand.tertiary)).opacity(0.6)
                        .mask {
                            Canvas { context, size in
                                PrintedLayers(count: layers, size: size, phase: phase).drawBeads(in: context, settled: .color(.black), heat: 0)
                            }
                        }
                    shapes.colorMultiply(tintColor)
                        .mask {
                            Canvas { context, size in
                                PrintedLayers(count: layers, size: size, phase: phase)
                                    .drawBeads(in: context, settled: nil, heat: 1, hot: .color(.black))
                            }
                        }
                    Canvas { context, size in
                        PrintedLayers(count: layers, size: size, phase: phase).drawHotEnd(in: context)
                    }
                    .clipShape(shape)
                }
            } else {
                content.redacted(reason: .placeholder)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(PrintedLayers.loadingLabel)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// The content as placeholder shapes, in gray, ready to be tinted.
    private var shapes: some View {
        content.redacted(reason: .placeholder).grayscale(1)
    }
}

/// Where a print is: `layer` counts the layers laid, with the fraction of the one being laid;
/// `cooled` goes on counting past the top, so the last layers cool while the print holds.
struct PrintPhase: Equatable {
    var layer: Double
    var cooled: Double
}

/// Plays the print in a loop at the motion policy's speed, or gives a fixed phase for
/// `progress`, or nil (a still placeholder) when motion is reduced or the speed is 0.
private struct PrintClock<Content: View>: View {
    let progress: Double?
    @ViewBuilder let content: (PrintPhase?) -> Content
    @Environment(\.forgeMotion) private var motion
    @State private var start = Date.now

    /// Printing takes four slow durations and the finished print holds for one, whatever the
    /// layer count: a loading loop of about two seconds, like the system's.
    private static var printing: Double { Tokens.Motion.Duration.slow * 4 }
    private static var hold: Double { Tokens.Motion.Duration.slow }

    var body: some View {
        if let progress {
            let fraction = min(max(progress, 0), 1)
            content(PrintPhase(layer: fraction, cooled: fraction))
        } else if motion.reduced || motion.speed <= 0 {
            content(nil)
        } else {
            TimelineView(.animation) { timeline in
                content(phase(at: timeline.date))
            }
        }
    }

    /// As fractions of the whole print; `PrintedLayers` multiplies by its layer count.
    private func phase(at date: Date) -> PrintPhase {
        let printing = motion.duration(Self.printing)
        let period = printing + motion.duration(Self.hold)
        let elapsed = max(0, date.timeIntervalSince(start)).truncatingRemainder(dividingBy: period)
        return PrintPhase(layer: min(1, elapsed / printing), cooled: elapsed / printing)
    }
}

/// The geometry and drawing of a print in a rectangle: `count` layers from the bottom, each a
/// bead with a seam above it, laid left to right then right to left.
public struct PrintedLayers {
    /// Enough layers to read as printing at a thumbnail's size without blurring into a wipe.
    public static let standardCount = 12

    static var loadingLabel: Text { Text(String(localized: "Loading", bundle: .module, comment: "Printing placeholder: what VoiceOver reads while content loads")) }

    let count: Int
    let size: CGSize
    /// Layers laid, with the fraction of the current one.
    let laid: Double
    /// Like `laid`, but continuing past the top while the print holds.
    let cooled: Double

    init(count: Int, size: CGSize, phase: PrintPhase) {
        self.count = count
        self.size = size
        laid = phase.layer * Double(count)
        cooled = phase.cooled * Double(count)
    }

    /// The newest layers glow, cooling over this many.
    private static let coolingLayers = 4.0

    private var height: CGFloat { size.height / CGFloat(count) }
    private var seam: CGFloat { min(1, height * 0.15) }
    private var current: Int { min(Int(laid), count) }
    private var fraction: Double { laid - Double(current) }

    /// Layer `index` (0 at the bottom), or its first `fraction` laid in its direction.
    private func bead(_ index: Int, fraction: Double = 1) -> CGRect {
        let width = size.width * fraction
        let x = index.isMultiple(of: 2) ? 0 : size.width - width
        let y = size.height - CGFloat(index + 1) * height
        return CGRect(x: x, y: y + seam, width: width, height: height - seam)
    }

    private func path(_ rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: min(rect.height / 2, 3), style: .continuous)
    }

    /// The laid beads in `settled` (or none), with the newest ones glowing in `hot` up to
    /// `heat` opacity.
    func drawBeads(in context: GraphicsContext, settled: GraphicsContext.Shading?, heat: Double,
                   hot: GraphicsContext.Shading = .style(.tint)) {
        if let settled {
            for index in 0..<current {
                context.fill(path(bead(index)), with: settled)
            }
            if current < count, fraction > 0 {
                context.fill(path(bead(current, fraction: fraction)), with: settled)
            }
        }
        guard heat > 0 else { return }
        for index in 0...min(current, count - 1) {
            let age = cooled - Double(index + 1)
            let glow = index == current ? 1 : 1 - age / Self.coolingLayers
            guard glow > 0 else { continue }
            var glowing = context
            glowing.opacity = heat * min(glow, 1)
            let rect = index == current ? bead(index, fraction: fraction) : bead(index)
            if rect.width > 0 { glowing.fill(path(rect), with: hot) }
        }
    }

    /// The hot line through the bead being laid, and the steel hot end at its tip.
    func drawHotEnd(in context: GraphicsContext) {
        guard current < count, fraction > 0 else { return }
        let rect = bead(current, fraction: fraction)
        let line = CGRect(x: rect.minX, y: rect.midY - max(0.5, rect.height * 0.12), width: rect.width,
                          height: max(1, rect.height * 0.24))
        context.fill(Path(line), with: .style(Tokens.Brand.emberLine))
        let tipX = current.isMultiple(of: 2) ? rect.maxX : rect.minX
        let nozzle = max(4, height * 1.2)
        var glow = context
        glow.addFilter(.blur(radius: nozzle * 0.4))
        glow.fill(Path(ellipseIn: CGRect(x: tipX - nozzle / 2, y: rect.midY - nozzle / 2, width: nozzle, height: nozzle)),
                  with: .style(Tokens.Brand.emberGlow.opacity(0.8)))
        var hotEnd = Path()
        hotEnd.move(to: CGPoint(x: tipX - nozzle * 0.5, y: rect.minY - nozzle))
        hotEnd.addLine(to: CGPoint(x: tipX + nozzle * 0.5, y: rect.minY - nozzle))
        hotEnd.addLine(to: CGPoint(x: tipX + nozzle * 0.15, y: rect.minY))
        hotEnd.addLine(to: CGPoint(x: tipX - nozzle * 0.15, y: rect.minY))
        hotEnd.closeSubpath()
        context.fill(hotEnd, with: .style(Tokens.Brand.tertiary))
    }
}
