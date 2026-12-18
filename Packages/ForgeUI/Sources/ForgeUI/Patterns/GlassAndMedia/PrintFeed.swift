// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A printer camera's picture, drawn in code: a part growing layer by layer on the bed while
/// the hotend sweeps across its top, under the enclosure's light, with sensor noise and the
/// camera's timestamp. It stands in for a real feed wherever one is needed (the Gallery, previews,
/// the camera backdrop), so nothing of anyone else's is ever shown.
///
/// Live, it redraws with the clock (`TimelineView`) at the motion policy's speed; with
/// `refreshInterval` it shows a new still every few seconds, the way a camera that only gives
/// snapshots does; with `moment` it's one fixed frame, the same every time, for cards and
/// snapshots. At speed 0 (`-ForgeMotionSpeed 0`) it holds `stillMoment`. A camera's picture is
/// content, so Reduce Motion doesn't stop it, as it doesn't stop a video.
public struct PrintFeed: View {
    /// What's on the bed.
    public enum Subject: String, CaseIterable, Sendable, Identifiable {
        /// A spiral vase, round and swelling.
        case vase
        /// A temperature tower that steps in at each block.
        case tower
        /// A storage bin with a lip.
        case bin
        public var id: String { rawValue }
    }

    /// How the enclosure is lit.
    public enum Lighting: String, CaseIterable, Sendable, Identifiable {
        /// A warm LED strip, the usual.
        case warm
        /// A cool white light.
        case cool
        /// Night vision: the camera's infrared, in gray.
        case infrared
        public var id: String { rawValue }
    }

    private let subject: Subject
    private let lighting: Lighting
    private let moment: Double?
    private let refreshInterval: Double?
    private let label: String?
    private let showsTimestamp: Bool
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - moment: seconds into the print loop to draw one still frame; nil runs the feed.
    ///   - refreshInterval: seconds between stills for a camera that only gives snapshots; nil is live video.
    ///   - label: the camera's own name in its timestamp line, such as "CAM 1".
    public init(subject: Subject = .vase, lighting: Lighting = .warm, moment: Double? = nil,
                refreshInterval: Double? = nil, label: String? = nil, showsTimestamp: Bool = true) {
        self.subject = subject
        self.lighting = lighting
        self.moment = moment
        self.refreshInterval = refreshInterval
        self.label = label
        self.showsTimestamp = showsTimestamp
    }

    /// The moment a still frame shows by default: the part about half printed.
    public static let stillMoment = 34.0

    public var body: some View {
        Group {
            if let moment {
                frame(time: moment, clock: Self.stillClock)
            } else if motion.speed <= 0 {
                frame(time: Self.stillMoment, clock: Self.stillClock)
            } else if let refreshInterval {
                TimelineView(.periodic(from: .now, by: max(1, refreshInterval))) { timeline in
                    frame(time: time(timeline.date), clock: Self.clock(timeline.date))
                }
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { timeline in
                    frame(time: time(timeline.date), clock: Self.clock(timeline.date))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Camera picture of a print in progress", bundle: .module,
                                 comment: "Generated camera feed: what VoiceOver reads for the picture"))
        .accessibilityAddTraits(.isImage)
    }

    /// Seconds into the loop at `date`, at the motion speed.
    private func time(_ date: Date) -> Double { date.timeIntervalSinceReferenceDate * motion.speed }

    private func frame(time: Double, clock: String) -> some View {
        Canvas { context, size in
            PrintFeedScene(subject: subject, lighting: lighting, time: time,
                           osd: showsTimestamp ? [label, clock].compactMap { $0 }.joined(separator: "  ") : nil)
                .draw(&context, size: size)
        }
    }

    /// The timestamp of every still frame, so stills draw the same on any machine.
    static let stillClock = "2026-12-15 14:32:07"

    static func clock(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func two(_ value: Int?) -> String { value.map { $0 < 10 ? "0\($0)" : "\($0)" } ?? "00" }
        return "\(parts.year ?? 2026)-\(two(parts.month))-\(two(parts.day)) \(two(parts.hour)):\(two(parts.minute)):\(two(parts.second))"
    }
}

/// One frame of the feed. Proportions are fractions of the frame, so it draws the same at any size.
struct PrintFeedScene {
    let subject: PrintFeed.Subject
    let lighting: PrintFeed.Lighting
    let time: Double
    let osd: String?

    /// How long one print takes to grow before the loop starts again.
    private static let cycle = 90.0

    /// 0…1 of the part built, never quite empty or done.
    var progress: Double {
        let offset: Double = switch subject {
        case .vase: 0
        case .tower: 31
        case .bin: 57
        }
        let phase = (time + offset).truncatingRemainder(dividingBy: Self.cycle) / Self.cycle
        return 0.1 + max(0, phase) * 0.82
    }

    func draw(_ context: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        guard w > 1, h > 1 else { return }

        // The enclosure's back wall, lit from the top.
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [tone(0.25, 0.21, 0.17), tone(0.10, 0.09, 0.08)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        for x in [0.06, 0.94] {
            context.fill(Path(CGRect(x: w * x - w * 0.025, y: 0, width: w * 0.05, height: h)), with: .color(tone(0.07, 0.07, 0.07)))
        }
        for index in 1...5 {
            let x = w * (0.12 + Double(index) * 0.13)
            context.stroke(Path { $0.move(to: CGPoint(x: x, y: h * 0.12)); $0.addLine(to: CGPoint(x: x, y: h * 0.7)) },
                           with: .color(tone(0.3, 0.27, 0.24, 0.25)), lineWidth: 1)
        }

        // The light strip and its glow: the brightest spot an overlay has to cope with.
        context.fill(Path(ellipseIn: CGRect(x: w * 0.05, y: -h * 0.25, width: w * 0.9, height: h * 0.6)),
                     with: .radialGradient(Gradient(colors: [tone(1, 0.92, 0.76, 0.45), .clear]),
                                           center: CGPoint(x: w * 0.5, y: h * 0.04), startRadius: 0, endRadius: w * 0.5))
        context.fill(Path(roundedRect: CGRect(x: w * 0.14, y: h * 0.025, width: w * 0.72, height: max(2, h * 0.018)),
                          cornerRadius: h * 0.009), with: .color(tone(1, 0.97, 0.9)))

        // The bed, in perspective, with a faint grid; it slides a little, as a bed slinger's does.
        let slide = sin(time * 0.8) * h * 0.006
        let bedBack = h * 0.7 + slide, bedFront = h * 0.97 + slide
        var bed = Path()
        bed.move(to: CGPoint(x: w * 0.24, y: bedBack))
        bed.addLine(to: CGPoint(x: w * 0.76, y: bedBack))
        bed.addLine(to: CGPoint(x: w * 0.93, y: bedFront))
        bed.addLine(to: CGPoint(x: w * 0.07, y: bedFront))
        bed.closeSubpath()
        context.fill(bed, with: .linearGradient(Gradient(colors: [tone(0.2, 0.19, 0.18), tone(0.13, 0.12, 0.12)]),
                                                startPoint: CGPoint(x: 0, y: bedBack), endPoint: CGPoint(x: 0, y: bedFront)))
        context.stroke(bed, with: .color(tone(0.55, 0.52, 0.48, 0.5)), lineWidth: 1)
        for step in 1..<8 {
            let f = Double(step) / 8
            context.stroke(Path {
                $0.move(to: CGPoint(x: w * 0.24 + w * 0.52 * f, y: bedBack))
                $0.addLine(to: CGPoint(x: w * 0.07 + w * 0.86 * f, y: bedFront))
            }, with: .color(tone(1, 1, 1, 0.05)), lineWidth: 0.6)
        }

        // The part.
        let cx = w * 0.5 + sin(time * 0.8) * w * 0.004
        let base = h * 0.84 + slide
        let tallest = h * 0.42
        let radius = w * 0.13
        let layers = 48
        let built = Int(progress * Double(layers))
        let layerHeight = tallest / Double(layers)
        let top = base - Double(built) * layerHeight
        let color = filament

        context.fill(Path(ellipseIn: CGRect(x: cx - radius * 1.25, y: base - radius * 0.14, width: radius * 2.5, height: radius * 0.34)),
                     with: .color(.black.opacity(0.45)))

        let heights = (0...max(2, built)).map { Double($0) / Double(max(2, built)) * Double(built) / Double(layers) }
        var body = Path()
        body.addLines(heights.map { CGPoint(x: cx - radius * profile($0), y: base - $0 * tallest) }
                      + heights.reversed().map { CGPoint(x: cx + radius * profile($0), y: base - $0 * tallest) })
        body.closeSubpath()
        let widest = radius * 1.2
        context.fill(body, with: .linearGradient(
            Gradient(stops: [.init(color: shade(color, 0.35), location: 0), .init(color: shade(color, 0.85), location: 0.35),
                             .init(color: shade(color, 1.15), location: 0.5), .init(color: shade(color, 0.7), location: 0.75),
                             .init(color: shade(color, 0.3), location: 1)]),
            startPoint: CGPoint(x: cx - widest, y: 0), endPoint: CGPoint(x: cx + widest, y: 0)))
        for index in stride(from: 1, to: built, by: 1) {
            let f = Double(index) / Double(layers)
            let y = base - f * tallest
            let r = radius * profile(f)
            context.stroke(Path { $0.move(to: CGPoint(x: cx - r, y: y)); $0.addLine(to: CGPoint(x: cx + r, y: y)) },
                           with: .color(.black.opacity(0.22)), lineWidth: 0.6)
        }

        // The top: open for the vase, a lighter cap for the others.
        let topRadius = radius * profile(Double(built) / Double(layers))
        let cap = CGRect(x: cx - topRadius, y: top - topRadius * 0.14, width: topRadius * 2, height: topRadius * 0.28)
        context.fill(Path(ellipseIn: cap), with: .color(shade(color, 1.1)))
        if subject == .vase {
            context.fill(Path(ellipseIn: cap.insetBy(dx: topRadius * 0.08, dy: topRadius * 0.025)), with: .color(shade(color, 0.35)))
        }

        // The hotend, sweeping across the layer it's laying down.
        let nozzleX = cx + topRadius * 0.92 * sin(time * 2.3)
        let nozzleY = top - h * 0.012
        let laid = CGRect(x: cx - topRadius, y: top - layerHeight, width: max(0, nozzleX - (cx - topRadius)), height: layerHeight)
        context.fill(Path(roundedRect: laid, cornerRadius: layerHeight / 2), with: .color(shade(color, 1.3)))

        let railY = nozzleY - h * 0.2
        context.fill(Path(CGRect(x: 0, y: railY, width: w, height: h * 0.03)),
                     with: .linearGradient(Gradient(colors: [tone(0.62, 0.62, 0.64), tone(0.3, 0.3, 0.32)]),
                                           startPoint: CGPoint(x: 0, y: railY), endPoint: CGPoint(x: 0, y: railY + h * 0.03)))
        var tube = Path()
        tube.move(to: CGPoint(x: nozzleX, y: nozzleY - h * 0.19))
        tube.addQuadCurve(to: CGPoint(x: w * 0.86, y: -h * 0.05), control: CGPoint(x: nozzleX + w * 0.05, y: h * 0.02))
        context.stroke(tube, with: .color(tone(0.92, 0.92, 0.9, 0.7)), lineWidth: max(1.5, w * 0.012))

        let shroud = CGRect(x: nozzleX - w * 0.075, y: nozzleY - h * 0.19, width: w * 0.15, height: h * 0.13)
        context.fill(Path(roundedRect: shroud, cornerRadius: w * 0.015), with: .color(tone(0.12, 0.12, 0.13)))
        context.stroke(Path(roundedRect: shroud, cornerRadius: w * 0.015), with: .color(tone(0.4, 0.4, 0.42, 0.6)), lineWidth: 1)
        let fan = CGPoint(x: shroud.midX, y: shroud.midY)
        let fanRadius = min(shroud.width, shroud.height) * 0.36
        context.fill(Path(ellipseIn: CGRect(x: fan.x - fanRadius, y: fan.y - fanRadius, width: fanRadius * 2, height: fanRadius * 2)),
                     with: .color(tone(0.05, 0.05, 0.05)))
        for blade in 0..<5 {
            let angle = time * 14 + Double(blade) * .pi * 2 / 5
            context.stroke(Path {
                $0.move(to: fan)
                $0.addLine(to: CGPoint(x: fan.x + cos(angle) * fanRadius * 0.85, y: fan.y + sin(angle) * fanRadius * 0.85))
            }, with: .color(tone(0.35, 0.35, 0.37)), lineWidth: max(1, fanRadius * 0.18))
        }
        let block = CGRect(x: nozzleX - w * 0.03, y: nozzleY - h * 0.06, width: w * 0.06, height: h * 0.035)
        context.fill(Path(block), with: .color(tone(0.66, 0.6, 0.48)))
        var nozzle = Path()
        nozzle.move(to: CGPoint(x: nozzleX - w * 0.012, y: block.maxY))
        nozzle.addLine(to: CGPoint(x: nozzleX + w * 0.012, y: block.maxY))
        nozzle.addLine(to: CGPoint(x: nozzleX, y: nozzleY))
        nozzle.closeSubpath()
        context.fill(nozzle, with: .color(tone(0.85, 0.66, 0.3)))
        let glow = Color(Tokens.Brand.emberGlow)
        context.fill(Path(ellipseIn: CGRect(x: nozzleX - w * 0.05, y: nozzleY - w * 0.05, width: w * 0.1, height: w * 0.1)),
                     with: .radialGradient(Gradient(colors: [lighting == .infrared ? .white.opacity(0.35) : glow.opacity(0.6), .clear]),
                                           center: CGPoint(x: nozzleX, y: nozzleY), startRadius: 0, endRadius: w * 0.05))

        // The sensor: grain that changes every frame, and darker corners.
        var grain = SeededRandom(seed: UInt64(max(0, Int(time * 24) % 100_000)))
        let specks = lighting == .infrared ? 420 : 260
        for _ in 0..<specks {
            let x = grain.next() * w, y = grain.next() * h, s = 0.8 + grain.next() * 1.4
            let light = grain.next() > 0.5
            context.fill(Path(CGRect(x: x, y: y, width: s, height: s)),
                         with: .color((light ? Color.white : .black).opacity(0.05 + grain.next() * 0.1)))
        }
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.55)]),
                                           center: CGPoint(x: w / 2, y: h / 2), startRadius: min(w, h) * 0.35, endRadius: max(w, h) * 0.75))

        if let osd {
            let text = Text(verbatim: osd).font(.system(.caption2, design: .monospaced))
            // Burned into the picture's bottom corner, where printer cameras put it, clear of the
            // titles that overlays set along the top.
            let origin = CGPoint(x: w - max(6, w * 0.025), y: h - max(6, h * 0.03))
            let room = origin.x - (w - origin.x)
            let resolved = context.resolve(text)
            if resolved.measure(in: CGSize(width: CGFloat.infinity, height: h)).width <= room {
                context.draw(text.foregroundStyle(.black.opacity(0.8)), at: CGPoint(x: origin.x + 1, y: origin.y + 1), anchor: .bottomTrailing)
                context.draw(text.foregroundStyle(.white.opacity(0.9)), at: origin, anchor: .bottomTrailing)
            } else {
                // Too long for one line at a large text size: it wraps up from the corner, never cut off (UI-44).
                let size = resolved.measure(in: CGSize(width: room, height: h))
                let frame = CGRect(x: origin.x - size.width, y: origin.y - size.height, width: size.width, height: size.height)
                context.draw(text.foregroundStyle(.black.opacity(0.8)), in: frame.offsetBy(dx: 1, dy: 1))
                context.draw(text.foregroundStyle(.white.opacity(0.9)), in: frame)
            }
        }
    }

    /// The part's half-width at a fraction of its height, as a fraction of its base radius.
    private func profile(_ f: Double) -> Double {
        switch subject {
        case .vase: 0.72 + 0.3 * sin(f * .pi * 1.5 + 0.35)
        case .tower: 1 - 0.07 * floor(f * 6) - (f * 6).truncatingRemainder(dividingBy: 1) * 0.02
        case .bin: f > 0.9 ? 1.06 : 1
        }
    }

    private var filament: (Double, Double, Double) {
        let token: TokenColor = switch subject {
        case .vase: Tokens.GCode.Tool.tool1
        case .tower: Tokens.GCode.Tool.tool2
        case .bin: Tokens.GCode.Tool.tool7
        }
        return (token.red, token.green, token.blue)
    }

    private func shade(_ color: (Double, Double, Double), _ amount: Double) -> Color {
        tone(min(1, color.0 * amount), min(1, color.1 * amount), min(1, color.2 * amount))
    }

    /// A color as this camera's light and sensor see it.
    private func tone(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
        switch lighting {
        case .warm: Color(red: r, green: g, blue: b, opacity: a)
        case .cool: Color(red: r * 0.86, green: min(1, g * 0.96), blue: min(1, b * 1.18 + 0.02), opacity: a)
        case .infrared:
            Color(white: min(1, (0.3 * r + 0.59 * g + 0.11 * b) * 1.3 + 0.05), opacity: a)
        }
    }
}

#Preview("Print feed") {
    VStack {
        PrintFeed(label: "CAM 1").aspectRatio(16 / 9, contentMode: .fit)
        HStack {
            PrintFeed(subject: .tower, lighting: .cool, moment: 12).aspectRatio(4 / 3, contentMode: .fit)
            PrintFeed(subject: .bin, lighting: .infrared, refreshInterval: 3).aspectRatio(4 / 3, contentMode: .fit)
        }
    }
    .padding()
}
