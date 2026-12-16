// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The screen overlays over a capture feed (`docs/plans/gallery-capture.md` §2, layer 3): what a
// camera screen draws on the picture. They take screen points, never ARKit types: CaptureKit
// projects the world, the kit draws values. Marks are white with a dark halo so they read over
// any picture; the accent appears only on what's selected or locked (rule 48); words sit on glass.

// MARK: - Coaching

/// One instruction at a time over the feed, as Object Capture and Measure coach: the next step in
/// words, with a symbol and an optional reading ("Move closer · 30 cm"). A `Label` in
/// `.labelStyle(.coaching(tone))`, on glass, which turns solid by itself with Reduce Transparency.
/// Over the style it adds the reading on a second line, a bounce when the symbol changes, and
/// tells VoiceOver it updates often; for a plain hint, the label style alone is enough. Give each
/// hint its own `id` so a new one replaces the last with a blur, and VoiceOver hears it.
public struct CoachingCapsule: View {
    public enum Tone: Sendable {
        /// The next step.
        case guide
        /// Something's wrong and the person can fix it: too dark, too fast.
        case caution
        /// The step is done.
        case done
    }

    private let text: Text
    private let detail: Text?
    private let systemImage: String?
    private let tone: Tone

    public init(_ text: Text, detail: Text? = nil, systemImage: String? = nil, tone: Tone = .guide) {
        self.text = text
        self.detail = detail
        self.systemImage = systemImage
        self.tone = tone
    }

    public var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 0) {
                text.textRole(.body).font(.subheadline.weight(.semibold))
                if let detail {
                    detail.textRole(.number).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
        } icon: {
            if let systemImage {
                Image(systemName: systemImage).symbolEffect(.bounce, value: systemImage)
            }
        }
        .labelStyle(.coaching(tone))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

public extension LabelStyle where Self == CapsuleLabelStyle {
    /// A coaching capsule over a capture feed: dark glass, large, the icon in the tone's color
    /// (caution and done use the status colors, never the accent).
    static func coaching(_ tone: CoachingCapsule.Tone = .guide) -> CapsuleLabelStyle {
        CapsuleLabelStyle(.darkGlass, size: .large, tint: tone.iconStyle, tintsTitle: false)
    }
}

extension CoachingCapsule.Tone {
    var iconStyle: AnyShapeStyle {
        switch self {
        case .guide: AnyShapeStyle(.primary)
        case .caution: AnyShapeStyle(Tokens.Color.Status.warning)
        case .done: AnyShapeStyle(Tokens.Color.Status.success)
        }
    }
}

// MARK: - Guide frame

/// The camera's rule-of-thirds grid, two lines each way in faint white over the picture, as the
/// Camera app draws it when Grid is on. It fills the space it's given and takes no touches.
public struct CaptureGrid: View {
    public init() {}

    public var body: some View {
        ThirdsGrid()
            .stroke(.white.opacity(StyleMetrics.guideLineOpacity), lineWidth: StyleMetrics.guideLineWidth)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Two lines each way, dividing the rect into thirds.
private struct ThirdsGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for third in 1...2 {
            let x = rect.minX + rect.width * Double(third) / 3, y = rect.minY + rect.height * Double(third) / 3
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }
}

/// "Put the part here": corner brackets around where the subject should sit. Searching, the
/// brackets breathe, unless motion is reduced; aligned, they settle on the subject; locked, they
/// close in, turn the accent and show a check, so the change is in the shape and a symbol, not
/// only the color (rule 42).
public struct GuideFrame: View {
    public enum Phase: Sendable, Equatable {
        case searching, aligned, locked
    }

    private let phase: Phase
    private let label: Text?
    @Environment(\.forgeMotion) private var motion
    @Environment(\.colorSchemeContrast) private var contrast

    /// Seconds for one breath in and out, as designed.
    private static let breath = 2.4

    public init(phase: Phase, label: Text? = nil) {
        self.phase = phase
        self.label = label
    }

    public var body: some View {
        let line = contrast == .increased ? 3.5 : 2.5
        let corners = GuideCorners(arm: phase == .locked ? 0.42 : 0.2)
        let breathes = phase == .searching && !motion.reduced && motion.speed > 0
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !breathes)) { timeline in
            ZStack {
                if phase == .searching {
                    RoundedRectangle(cornerRadius: Tokens.Radius.l)
                        .strokeBorder(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [Tokens.Spacing.xs, Tokens.Spacing.xs]))
                }
                corners.stroke(.black.opacity(contrast == .increased ? 0.7 : 0.4), style: StrokeStyle(lineWidth: line + 2.5, lineCap: .round, lineJoin: .round))
                corners.stroke(phase == .locked ? AnyShapeStyle(.tint) : AnyShapeStyle(.white),
                               style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
            }
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: phase, moves: true)
            .scaleEffect(breathes ? breathScale(at: timeline.date) : 1)
        }
        .overlay(alignment: .top) {
            if phase == .locked || label != nil {
                HStack(spacing: Tokens.Spacing.xs) {
                    if phase == .locked {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.tint)
                            .transition(.symbolEffect(.drawOn))
                    }
                    label?.textRole(.caption).font(.caption.weight(.semibold))
                }
                .padding(.horizontal, Tokens.Spacing.s)
                .padding(.vertical, Tokens.Spacing.xxs)
                .glassEffect(.regular, in: .capsule)
                .environment(\.colorScheme, .dark)
                .alignmentGuide(.top) { $0[.bottom] + Tokens.Spacing.s }
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: phase)
        .sensoryFeedback(.success, trigger: phase == .locked) { _, locked in locked }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Guide frame", bundle: .module, comment: "Guide frame: VoiceOver name"))
        .accessibilityValue(phaseText)
    }

    private var phaseText: Text {
        switch phase {
        case .searching: Text("Looking for the part", bundle: .module, comment: "Guide frame: VoiceOver state while searching")
        case .aligned: Text("Part in the frame", bundle: .module, comment: "Guide frame: VoiceOver state when aligned")
        case .locked: Text("Locked", bundle: .module, comment: "Guide frame: VoiceOver state when locked on the part")
        }
    }

    /// 1 to 1.04 and back, eased like a breath, once every `breath` seconds at the motion's speed.
    private func breathScale(at date: Date) -> Double {
        let cycle = date.timeIntervalSinceReferenceDate / motion.duration(Self.breath)
        return 1 + 0.02 * (1 - cos(cycle * 2 * .pi))
    }
}

/// Four corner brackets whose arms grow along the edges: `arm` is a fraction of the shorter side.
struct GuideCorners: Shape {
    var arm: Double
    var animatableData: Double {
        get { arm }
        set { arm = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let length = min(rect.width, rect.height) * arm
        let radius = min(Tokens.Radius.l, length / 2)
        for (corner, dx, dy) in [(CGPoint(x: rect.minX, y: rect.minY), 1.0, 1.0), (CGPoint(x: rect.maxX, y: rect.minY), -1, 1),
                                 (CGPoint(x: rect.maxX, y: rect.maxY), -1, -1), (CGPoint(x: rect.minX, y: rect.maxY), 1, -1)] {
            path.move(to: CGPoint(x: corner.x + dx * length, y: corner.y))
            path.addArc(tangent1End: corner, tangent2End: CGPoint(x: corner.x, y: corner.y + dy * length), radius: radius)
            path.addLine(to: CGPoint(x: corner.x, y: corner.y + dy * length))
        }
        return path
    }
}

// MARK: - Coverage ring

/// How much of the subject the photos cover, around it like Object Capture's dial: a `Gauge` of
/// the total in `CoverageGaugeStyle`, which shows each side as ticks lit where it's been
/// photographed, thin sides marked with an outer dash and the caution color, a pointer where the
/// phone is now, and the top as its own `Gauge`. Lay it on the desk with `tilted`. VoiceOver reads
/// the gauge: the total and the thin sides.
///
/// Object Capture draws its own dial inside `ObjectCaptureView`, which is used as is there; this
/// is for the photo-series scan, where we take the pictures.
public struct CoverageRing: View {
    private let sides: [Double]
    private let top: Double
    private let heading: Double?
    private let thinBelow: Double
    private let tilted: Bool
    private let summary: Text?

    /// - Parameters:
    ///   - sides: coverage of each side, 0…1, clockwise from the front.
    ///   - top: coverage of the top, 0…1.
    ///   - heading: degrees clockwise from the front where the phone is now.
    ///   - thinBelow: a side with some coverage below this is thin.
    ///   - summary: what VoiceOver adds after the total: "Thin on the back left".
    public init(sides: [Double], top: Double, heading: Double? = nil, thinBelow: Double = 0.5, tilted: Bool = false,
                summary: Text? = nil) {
        self.sides = sides.isEmpty ? [0] : sides
        self.top = top
        self.heading = heading
        self.thinBelow = thinBelow
        self.tilted = tilted
        self.summary = summary
    }

    /// The share of the whole subject covered, sides and top together.
    public var total: Double {
        (sides.reduce(0) { $0 + min(max($1, 0), 1) } + min(max(top, 0), 1)) / Double(sides.count + 1)
    }

    public var body: some View {
        Gauge(value: total) {
            Text("Coverage", bundle: .module, comment: "Coverage ring: VoiceOver name")
        } currentValueLabel: {
            Text(total, format: .percent.precision(.fractionLength(0)))
        }
        .gaugeStyle(.coverage(sides: sides, top: top, heading: heading, thinBelow: thinBelow, tilted: tilted))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Coverage", bundle: .module, comment: "Coverage ring: VoiceOver name"))
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: Text {
        let percent = Text(total, format: .percent.precision(.fractionLength(0)))
        guard let summary else { return percent }
        return Text("\(percent), \(summary)", bundle: .module, comment: "Coverage ring: VoiceOver value, the total then what's thin")
    }
}

/// A gauge drawn as a coverage ring: the gauge's value is the total, and the style shows the
/// breakdown it's made of, side by side.
public struct CoverageGaugeStyle: GaugeStyle {
    private let sides: [Double]
    private let top: Double
    private let heading: Double?
    private let thinBelow: Double
    private let tilted: Bool

    public init(sides: [Double], top: Double, heading: Double? = nil, thinBelow: Double = 0.5, tilted: Bool = false) {
        self.sides = sides.isEmpty ? [0] : sides
        self.top = top
        self.heading = heading
        self.thinBelow = thinBelow
        self.tilted = tilted
    }

    public func makeBody(configuration: Configuration) -> some View {
        CoverageRingBody(sides: sides, top: top, heading: heading, thinBelow: thinBelow, tilted: tilted)
    }
}

private struct CoverageRingBody: View {
    let sides: [Double]
    let top: Double
    let heading: Double?
    let thinBelow: Double
    let tilted: Bool
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        ZStack {
            Canvas { context, size in draw(&context, size: size) }
                .rotation3DEffect(.degrees(tilted ? 62 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
            Gauge(value: min(max(top, 0), 1)) {
                Image(systemName: "arrow.up.to.line")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(.white)
            .scaleEffect(0.62)
            .frame(maxHeight: .infinity, alignment: .top)
            .offset(y: tilted ? -Tokens.Spacing.xl : -Tokens.Spacing.l)
            .accessibilityHidden(true)
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.colorScheme, .dark)
        .transaction(value: tilted) { [reduced = motion.reduced] in if reduced { $0.animation = nil } }
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = min(size.width, size.height) / 2 - Tokens.Spacing.s
        let tickLength = outer * 0.16
        let ticksPerSide = max(3, 72 / sides.count)
        let count = ticksPerSide * sides.count
        let halo = contrast == .increased ? 0.7 : 0.4
        for tick in 0..<count {
            let side = tick / ticksPerSide
            let within = (Double(tick % ticksPerSide) + 0.5) / Double(ticksPerSide)
            let coverage = min(max(sides[side], 0), 1)
            // A side lights from its middle outwards as it fills.
            let lit = abs(within - 0.5) * 2 <= coverage + 0.001 && coverage > 0
            let thin = coverage > 0 && coverage < thinBelow
            let angle = (Double(tick) / Double(count)) * 2 * .pi - .pi / 2 - .pi / Double(sides.count)
            let inner = outer - (lit ? tickLength : tickLength * 0.6)
            var path = Path()
            path.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
            path.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
            let color: Color = lit ? (thin ? Color(Tokens.Color.Status.warning) : .white) : .white.opacity(0.28)
            context.stroke(path, with: .color(.black.opacity(halo)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lit ? 2.5 : 1.5, lineCap: .round))
        }
        // Thin sides: a dashed arc outside the ticks, so it isn't told by color alone (rule 42).
        for (index, coverage) in sides.enumerated() where coverage > 0 && coverage < thinBelow {
            let span = 2 * Double.pi / Double(sides.count)
            let start = Double(index) * span - .pi / 2 - span / 2
            var arc = Path()
            arc.addArc(center: center, radius: outer + Tokens.Spacing.xs, startAngle: .radians(start + span * 0.15),
                       endAngle: .radians(start + span * 0.85), clockwise: false)
            context.stroke(arc, with: .color(Color(Tokens.Color.Status.warning)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 4]))
        }
        if let heading {
            let angle = heading * .pi / 180 - .pi / 2
            let tip = CGPoint(x: center.x + cos(angle) * (outer - tickLength - Tokens.Spacing.xs),
                              y: center.y + sin(angle) * (outer - tickLength - Tokens.Spacing.xs))
            let back = outer - tickLength - Tokens.Spacing.m
            var pointer = Path()
            pointer.move(to: tip)
            pointer.addLine(to: CGPoint(x: center.x + cos(angle + 0.06) * back, y: center.y + sin(angle + 0.06) * back))
            pointer.addLine(to: CGPoint(x: center.x + cos(angle - 0.06) * back, y: center.y + sin(angle - 0.06) * back))
            pointer.closeSubpath()
            context.fill(pointer, with: .color(.white))
            context.stroke(pointer, with: .color(.black.opacity(halo)), lineWidth: 1)
        }
    }
}

// MARK: - Measurement callout

/// A measurement between two points on the picture: a line with end marks, and its reading in a
/// glass capsule beside the middle ("84 mm", "LiDAR ±2 mm"). A rough reading is dashed and says
/// its tolerance in words (rule 42); the selected one takes the accent (rule 48). Points are in
/// the overlay's own space, as CaptureKit projects them.
public struct MeasurementCallout: View {
    private let from: CGPoint
    private let to: CGPoint
    private let value: Text
    private let detail: Text?
    private let isRough: Bool
    private let isSelected: Bool
    private let labelSide: Double
    @Environment(\.colorSchemeContrast) private var contrast

    /// - Parameters:
    ///   - labelSide: which side of the line the reading sits, 1 or -1.
    public init(from: CGPoint, to: CGPoint, value: Text, detail: Text? = nil, isRough: Bool = false, isSelected: Bool = false,
                labelSide: Double = 1) {
        self.from = from
        self.to = to
        self.value = value
        self.detail = detail
        self.isRough = isRough
        self.isSelected = isSelected
        self.labelSide = labelSide < 0 ? -1 : 1
    }

    public var body: some View {
        let style: AnyShapeStyle = isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white)
        let line = contrast == .increased ? 3.0 : 2.0
        let dash: [CGFloat] = isRough ? [Tokens.Spacing.s, Tokens.Spacing.xs] : []
        let dx = to.x - from.x, dy = to.y - from.y
        let length = max(hypot(dx, dy), 1)
        let normal = CGPoint(x: -dy / length * labelSide, y: dx / length * labelSide)
        let mid = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
        let offset = Tokens.Spacing.xl + Tokens.Spacing.s
        ZStack(alignment: .topLeading) {
            Group {
                Path { $0.move(to: from); $0.addLine(to: to) }
                    .stroke(.black.opacity(0.45), style: StrokeStyle(lineWidth: line + 2.5, lineCap: .round, dash: dash))
                Path { $0.move(to: from); $0.addLine(to: to) }
                    .stroke(style, style: StrokeStyle(lineWidth: line, lineCap: .round, dash: dash))
                ForEach(0..<2, id: \.self) { end in
                    Circle()
                        .fill(style)
                        .stroke(.black.opacity(0.45), lineWidth: 1)
                        .frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
                        .position(end == 0 ? from : to)
                }
                Path { $0.move(to: mid); $0.addLine(to: CGPoint(x: mid.x + normal.x * offset * 0.6, y: mid.y + normal.y * offset * 0.6)) }
                    .stroke(style, lineWidth: 1)
            }
            .accessibilityHidden(true)
            HStack(spacing: Tokens.Spacing.xs) {
                value.textRole(.number).font(.subheadline.weight(.bold)).monospacedDigit()
                if let detail {
                    detail.textRole(.caption).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .padding(.horizontal, Tokens.Spacing.s)
            .padding(.vertical, Tokens.Spacing.xs)
            .glassEffect(.regular, in: .capsule)
            .fixedSize()
            .position(x: mid.x + normal.x * offset, y: mid.y + normal.y * offset)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
        .environment(\.colorScheme, .dark)
        .paced(value: isSelected)
    }
}

// MARK: - AR pins

/// A label on a point in the room, as Measure and Maps pin: a dot on the point, a leader line up
/// to a glass label. Selected, it takes the accent and shows its detail. Points come projected
/// from the world, so the pin follows its anchor as the phone moves.
public struct CapturePin: Identifiable, Sendable {
    public let id: String
    public var anchor: CGPoint
    public var title: Text
    public var detail: Text?
    public var systemImage: String?

    public init(id: String, anchor: CGPoint, title: Text, detail: Text? = nil, systemImage: String? = nil) {
        self.id = id
        self.anchor = anchor
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
    }
}

/// Pins over the feed. Labels rise above their anchors and lean away from the nearest neighbor,
/// so close pins don't cover each other; tap a label to select it. VoiceOver reads each pin as a
/// button, with its detail.
public struct CapturePinsOverlay: View {
    private let pins: [CapturePin]
    @Binding private var selection: String?
    private let rise: Double
    @Environment(\.forgeMotion) private var motion

    /// - Parameter rise: how far above its anchor a label sits, in points.
    public init(pins: [CapturePin], selection: Binding<String?>, rise: Double = Tokens.Size.hitTarget * 1.3) {
        self.pins = pins
        _selection = selection
        self.rise = rise
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(pins.enumerated()), id: \.element.id) { index, pin in
                let lean = leaning(index)
                let label = CGPoint(x: pin.anchor.x + lean * rise * 0.45, y: pin.anchor.y - rise * (index.isMultiple(of: 2) ? 1 : 1.35))
                let selected = selection == pin.id
                Group {
                    Path { $0.move(to: pin.anchor); $0.addLine(to: label) }
                        .stroke(.black.opacity(0.4), lineWidth: 3)
                    Path { $0.move(to: pin.anchor); $0.addLine(to: label) }
                        .stroke(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white), lineWidth: 1.5)
                    Circle()
                        .fill(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
                        .stroke(.black.opacity(0.45), lineWidth: 1)
                        .frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
                        .position(pin.anchor)
                }
                .accessibilityHidden(true)
                Button {
                    selection = selected ? nil : pin.id
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Label { pin.title } icon: { pin.systemImage.map { Image(systemName: $0) } }
                            .textRole(.caption)
                            .font(.caption.weight(.semibold))
                        if selected, let detail = pin.detail {
                            detail.textRole(.caption).font(.caption2).foregroundStyle(.secondary)
                                .transition(motion.transition(AnyTransition(.blurReplace)))
                        }
                    }
                    .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xs)
                    .frame(minHeight: Tokens.Size.hitTarget * 0.75)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: Tokens.Radius.l))
                .fixedSize()
                .position(label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .environment(\.colorScheme, .dark)
        .paced(value: selection, moves: true)
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// -1 to lean left, 1 to lean right: away from the closest other pin.
    private func leaning(_ index: Int) -> Double {
        let anchor = pins[index].anchor
        let others = pins.enumerated().filter { $0.offset != index }.map(\.element.anchor)
        guard let nearest = others.min(by: { hypot($0.x - anchor.x, $0.y - anchor.y) < hypot($1.x - anchor.x, $1.y - anchor.y) })
        else { return 0 }
        return nearest.x > anchor.x ? -1 : 1
    }
}

// MARK: - Bounding box

/// A box around the subject: twelve edges between eight projected corners (the bottom four, then
/// the top four), with edges behind the subject dashed, dots on the corners you can see, and
/// the size beside the front top edge. Locked, it takes the accent (rule 48).
public struct CaptureBoundingBox: View {
    private let corners: [CGPoint]
    private let hidden: Set<Int>
    private let size: Text?
    private let isLocked: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    private static let edges: [(Int, Int)] = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4),
                                              (0, 4), (1, 5), (2, 6), (3, 7)]

    /// - Parameters:
    ///   - corners: eight points: the bottom four counterclockwise from front left, then the top four.
    ///   - hidden: corners behind the subject; their edges are dashed.
    public init(corners: [CGPoint], hidden: Set<Int> = [], size: Text? = nil, isLocked: Bool = false) {
        self.corners = corners.count == 8 ? corners : Array(repeating: .zero, count: 8)
        self.hidden = hidden
        self.size = size
        self.isLocked = isLocked
    }

    public var body: some View {
        let style: AnyShapeStyle = isLocked ? AnyShapeStyle(.tint) : AnyShapeStyle(.white)
        let width = contrast == .increased ? 2.5 : 1.5
        ZStack(alignment: .topLeading) {
            Group {
                edgePath(hiddenEdges: false).stroke(.black.opacity(0.4), lineWidth: width + 2)
                edgePath(hiddenEdges: false).stroke(style, lineWidth: width)
                edgePath(hiddenEdges: true).stroke(style.opacity(0.7), style: StrokeStyle(lineWidth: width * 0.8, dash: [4, 4]))
                ForEach(corners.indices.filter { !hidden.contains($0) }, id: \.self) { index in
                    Circle().fill(style).stroke(.black.opacity(0.4), lineWidth: 1)
                        .frame(width: Tokens.Size.statusDot * 0.8, height: Tokens.Size.statusDot * 0.8)
                        .position(corners[index])
                }
            }
            .accessibilityHidden(true)
            if let size {
                size.textRole(.number)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xxs)
                    .glassEffect(.regular, in: .capsule)
                    .fixedSize()
                    .position(labelPoint)
            }
        }
        .environment(\.colorScheme, .dark)
        .paced(value: isLocked)
    }

    private func edgePath(hiddenEdges: Bool) -> Path {
        var path = Path()
        for (a, b) in Self.edges where (hidden.contains(a) || hidden.contains(b)) == hiddenEdges {
            path.move(to: corners[a])
            path.addLine(to: corners[b])
        }
        return path
    }

    /// Above the highest visible top edge's middle.
    private var labelPoint: CGPoint {
        let tops = [(4, 5), (5, 6), (6, 7), (7, 4)].filter { !hidden.contains($0.0) && !hidden.contains($0.1) }
        let edge = tops.min { (corners[$0.0].y + corners[$0.1].y) < (corners[$1.0].y + corners[$1.1].y) } ?? (4, 5)
        let a = corners[edge.0], b = corners[edge.1]
        return CGPoint(x: (a.x + b.x) / 2, y: min(a.y, b.y) - Tokens.Spacing.l)
    }
}

// MARK: - Countdown and level

/// The self-timer: the seconds left, counting down in place in a draining ring, on glass. A tick
/// each second. With Reduce Motion the ring still drains (it's the information) and the number
/// swaps without rolling.
public struct CaptureCountdown: View {
    private let remaining: Int
    private let total: Int
    @ScaledMetric(relativeTo: .largeTitle) private var side: Double = 96
    @Environment(\.forgeMotion) private var motion

    public init(remaining: Int, total: Int) {
        self.remaining = remaining
        self.total = max(1, total)
    }

    public var body: some View {
        Gauge(value: Double(remaining), in: 0...Double(total)) {
            Text("Timer", bundle: .module, comment: "Capture countdown: VoiceOver name")
        } currentValueLabel: {
            Text(remaining, format: .number)
                .font(.largeTitle.weight(.bold))
                .contentTransition(motion.reduced ? .opacity : .numericText(countsDown: true))
                .paced(value: remaining)
        }
        .gaugeStyle(.ring(tint: .white, lineWidth: StyleMetrics.thinRingWidth))
        .animation(motion.speed > 0 ? .linear(duration: motion.duration(1)) : nil, value: remaining)
        .padding(Tokens.Spacing.m)
        .frame(width: side, height: side)
        .glassEffect(.regular, in: .circle)
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: remaining)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Timer", bundle: .module, comment: "Capture countdown: VoiceOver name"))
        .accessibilityValue(Text(remaining, format: .number))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Is the phone level? A horizon as Camera draws it: two short marks fixed to the screen and a
/// line between them that turns with the phone. Level, the three join into one line in the
/// accent with a tap. Seen from above (`facingDown`), two crosses that meet when the phone is flat
/// over the part.
public struct CaptureLevel: View {
    private let roll: Double
    private let pitch: Double
    private let facingDown: Bool
    private let tolerance: Double

    /// - Parameters:
    ///   - roll: degrees the phone is turned from level.
    ///   - pitch: degrees it's tipped from flat, when `facingDown`.
    public init(roll: Double, pitch: Double = 0, facingDown: Bool = false, tolerance: Double = 1) {
        self.roll = roll
        self.pitch = pitch
        self.facingDown = facingDown
        self.tolerance = tolerance
    }

    private var isLevel: Bool {
        abs(roll) <= tolerance && (!facingDown || abs(pitch) <= tolerance)
    }

    public var body: some View {
        Gauge(value: min(max(roll, -LevelGaugeStyle.range), LevelGaugeStyle.range),
              in: -LevelGaugeStyle.range...LevelGaugeStyle.range) {
            Text("Level", bundle: .module, comment: "Capture level: VoiceOver name")
        }
        .gaugeStyle(.level(pitch: pitch, facingDown: facingDown, tolerance: tolerance))
        .sensoryFeedback(.impact(weight: .light), trigger: isLevel) { _, level in level }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Level", bundle: .module, comment: "Capture level: VoiceOver name"))
        .accessibilityValue(isLevel ? Text("Level", bundle: .module, comment: "Capture level: VoiceOver state when level")
                                    : Text("\(Int(roll.rounded()))°", bundle: .module, comment: "Capture level: degrees from level"))
    }
}

/// A gauge of the phone's roll, from -`range` to `range` degrees, drawn as Camera's level: a
/// horizon line between two fixed marks that joins them in the accent when level, or two crosses
/// that meet when `facingDown`.
public struct LevelGaugeStyle: GaugeStyle {
    /// The degrees either way the gauge spans.
    public static let range = 45.0
    private let pitch: Double
    private let facingDown: Bool
    private let tolerance: Double

    public init(pitch: Double = 0, facingDown: Bool = false, tolerance: Double = 1) {
        self.pitch = pitch
        self.facingDown = facingDown
        self.tolerance = tolerance
    }

    public func makeBody(configuration: Configuration) -> some View {
        let roll = (configuration.value - 0.5) * 2 * Self.range
        let level = abs(roll) <= tolerance && (!facingDown || abs(pitch) <= tolerance)
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let color: GraphicsContext.Shading = level ? .style(.tint) : .color(.white)
            func line(_ path: Path, width: Double) {
                context.stroke(path, with: .color(.black.opacity(0.4)), style: StrokeStyle(lineWidth: width + 2, lineCap: .round))
                context.stroke(path, with: color, style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            if facingDown {
                let arm = min(size.width, size.height) * 0.14
                func cross(at point: CGPoint) -> Path {
                    Path { path in
                        path.move(to: CGPoint(x: point.x - arm, y: point.y)); path.addLine(to: CGPoint(x: point.x + arm, y: point.y))
                        path.move(to: CGPoint(x: point.x, y: point.y - arm)); path.addLine(to: CGPoint(x: point.x, y: point.y + arm))
                    }
                }
                line(cross(at: center), width: 1.5)
                let off = CGPoint(x: center.x + roll * 3, y: center.y + pitch * 3)
                line(cross(at: off), width: level ? 2.5 : 1.5)
            } else {
                let span = size.width * 0.36
                let gap = size.width * 0.06
                if level {
                    line(Path { $0.move(to: CGPoint(x: center.x - span - gap * 1.5, y: center.y)); $0.addLine(to: CGPoint(x: center.x + span + gap * 1.5, y: center.y)) }, width: 2)
                } else {
                    line(Path { $0.move(to: CGPoint(x: center.x - span - gap * 1.5, y: center.y)); $0.addLine(to: CGPoint(x: center.x - span - gap * 0.5, y: center.y)) }, width: 2)
                    line(Path { $0.move(to: CGPoint(x: center.x + span + gap * 0.5, y: center.y)); $0.addLine(to: CGPoint(x: center.x + span + gap * 1.5, y: center.y)) }, width: 2)
                    let angle = -roll * .pi / 180
                    line(Path {
                        $0.move(to: CGPoint(x: center.x - cos(angle) * span, y: center.y - sin(angle) * span))
                        $0.addLine(to: CGPoint(x: center.x + cos(angle) * span, y: center.y + sin(angle) * span))
                    }, width: 1.5)
                }
            }
        }
    }
}

// MARK: - Focus marks

/// Where focus and exposure are held, as Camera marks them. Focusing, a white square that
/// settles; locked, it turns the accent with "AE/AF Lock" (or the caller's words) above it;
/// tracking, brackets that follow the subject while focus holds on it ("Subject held").
/// For the tap-and-drag gesture itself, use `FocusExposureOverlay`.
public struct CaptureFocusMark: View {
    public enum Phase: Sendable, Equatable {
        case focusing, locked, tracking
    }

    private let state: Phase
    private let label: Text?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.forgeMotion) private var motion

    public init(_ state: Phase, label: Text? = nil) {
        self.state = state
        self.label = label
    }

    public var body: some View {
        let width = contrast == .increased ? 2.5 : 1.5
        let style: AnyShapeStyle = state == .locked ? AnyShapeStyle(.tint) : AnyShapeStyle(.white)
        Group {
            if state == .tracking {
                ZStack {
                    GuideCorners(arm: 0.24).stroke(.black.opacity(0.4), lineWidth: width + 2)
                    GuideCorners(arm: 0.24).stroke(style, lineWidth: width)
                }
            } else {
                ZStack {
                    Rectangle().stroke(.black.opacity(0.4), lineWidth: width + 2)
                    Rectangle().stroke(style, lineWidth: width)
                }
                .scaleEffect(state == .focusing || motion.reduced ? 1 : 0.92)
            }
        }
        .overlay(alignment: .top) {
            if let label, state != .focusing {
                label.textRole(.caption)
                    .font(.caption2.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(style)
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xxs)
                    .glassEffect(.regular, in: .capsule)
                    .fixedSize()
                    .alignmentGuide(.top) { $0[.bottom] + Tokens.Spacing.s }
                    .transition(.opacity)
            }
        }
        .environment(\.colorScheme, .dark)
        .paced(value: state)
        .sensoryFeedback(.impact(weight: .medium), trigger: state == .locked) { _, locked in locked }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Badges

/// A small status on the feed: Macro, LiDAR ±2 mm, Low Light, Warm Phone. A symbol and a word on
/// glass; caution in the caution color and its own symbol; a feature that's on (Macro) in the
/// accent, since it's a choice the person can turn off (rule 48). A `Label` in
/// `.labelStyle(.captureBadge(tone))`; over the style it adds a bounce of the symbol when the
/// badge appears.
public struct CaptureBadge: View {
    public enum Tone: Sendable {
        /// A plain reading: the depth source and its tolerance.
        case info
        /// Something the person may want to fix.
        case caution
        /// A feature that's on and can be turned off.
        case on
    }

    private let title: Text
    private let systemImage: String
    private let tone: Tone
    @State private var appeared = false

    public init(_ title: Text, systemImage: String, tone: Tone = .info) {
        self.title = title
        self.systemImage = systemImage
        self.tone = tone
    }

    public var body: some View {
        Label {
            title
        } icon: {
            Image(systemName: systemImage).symbolEffect(.bounce, value: appeared)
        }
        .labelStyle(.captureBadge(tone))
        .onAppear { appeared = true }
    }
}

public extension LabelStyle where Self == CapsuleLabelStyle {
    /// A small status capsule over a capture feed, colored by tone:
    /// `Label("Macro", systemImage: "camera.macro").labelStyle(.captureBadge(.on))`.
    static func captureBadge(_ tone: CaptureBadge.Tone = .info) -> CapsuleLabelStyle {
        let style = CapsuleLabelStyle(.darkGlass, size: .small, tint: tone.style)
        return tone == .on ? style.drawingInheritedTint() : style
    }
}

extension CaptureBadge.Tone {
    /// The tint a badge sets inside itself; `on` draws in the one it inherits.
    var style: AnyShapeStyle? {
        switch self {
        case .info, .on: nil
        case .caution: AnyShapeStyle(Tokens.Color.Status.warning)
        }
    }
}

// MARK: - Short forms

public extension GaugeStyle where Self == LevelGaugeStyle {
    /// A level: the gauge's value is the roll, in degrees.
    static func level(pitch: Double = 0, facingDown: Bool = false, tolerance: Double = 1) -> LevelGaugeStyle {
        LevelGaugeStyle(pitch: pitch, facingDown: facingDown, tolerance: tolerance)
    }
}

public extension GaugeStyle where Self == CoverageGaugeStyle {
    /// Object Capture's coverage around the subject: the gauge's value is the total, `sides` each
    /// side's share.
    static func coverage(sides: [Double], top: Double, heading: Double? = nil, thinBelow: Double = 0.5,
                         tilted: Bool = false) -> CoverageGaugeStyle {
        CoverageGaugeStyle(sides: sides, top: top, heading: heading, thinBelow: thinBelow, tilted: tilted)
    }
}
