// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a drag on a transform handle changes.
public enum TransformTool: String, CaseIterable, Identifiable, Sendable {
    case move, rotate, scale
    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .move: "arrow.up.and.down.and.arrow.left.and.right"
        case .rotate: "arrow.trianglehead.2.clockwise.rotate.90"
        case .scale: "arrow.up.left.and.arrow.down.right"
        }
    }
}

/// Handles on the selected part on the plate: drag the middle to move it, the ring's knob to
/// turn it, the corner to scale it. With snapping, it moves on the grid, turns in 15° steps and
/// scales in 5% steps, and a haptic ticks at each step. The selection's outline and the turning
/// ring are outlined (a white line with a dark halo) and the handles are glass, as the plate's
/// overlay treatment has it. VoiceOver moves, turns and scales it with actions.
///
/// Lay it over a `BuildPlate` of the same size and plate, so the handles land on the part.
public struct TransformHandles: View {
    @Binding private var part: PlatePart
    private let tools: Set<TransformTool>
    private let snapping: Bool
    private let grid: Double
    private let plate: CGSize
    private let readout: (PlatePart, TransformTool) -> Text
    @State private var active: TransformTool?
    @State private var start: PlatePart?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.tintColor) private var tintColor

    /// - Parameters:
    ///   - grid: the snapping grid, in millimeters.
    ///   - readout: the words shown while a handle is dragged, such as "X 72 · Y 128 mm".
    public init(part: Binding<PlatePart>, tools: Set<TransformTool> = Set(TransformTool.allCases), snapping: Bool = true,
                grid: Double = 10, plate: CGSize = CGSize(width: 220, height: 220),
                readout: @escaping (PlatePart, TransformTool) -> Text) {
        _part = part
        self.tools = tools
        self.snapping = snapping
        self.grid = grid
        self.plate = plate
        self.readout = readout
    }

    public var body: some View {
        GeometryReader { proxy in
            let projection = PlateProjection(size: proxy.size, plate: plate)
            let rise = projection.scale(at: part.center) * part.height
            let ground = projection.point(part.center)
            ZStack {
                outline(projection)
                if tools.contains(.rotate) { ring(projection) }
                if tools.contains(.move) {
                    handle(.move).position(x: ground.x, y: ground.y - rise / 2)
                        .gesture(moveGesture(projection))
                }
                if tools.contains(.rotate) {
                    handle(.rotate).position(projection.point(knob))
                        .gesture(rotateGesture(projection))
                }
                if tools.contains(.scale) {
                    handle(.scale).position(projection.point(part.footprint[2]))
                        .gesture(scaleGesture(projection))
                }
                if let active {
                    readout(part, active)
                        .textRole(.number)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, Tokens.Spacing.s)
                        .padding(.vertical, Tokens.Spacing.xs)
                        .glassEffect(.regular, in: .capsule)
                        .fixedSize()
                        .position(x: ground.x, y: max(Tokens.Spacing.l, ground.y - rise - Tokens.Spacing.xxl))
                        .transition(.opacity)
                }
            }
            .coordinateSpace(.named(Self.space))
        }
        .opacity(isEnabled ? 1 : 0.5)
        .sensoryFeedback(.selection, trigger: stepKey)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Selected part", bundle: .module, comment: "Transform handles: VoiceOver name"))
        .accessibilityValue(readout(part, .move))
        .accessibilityAction(named: Text("Move Left", bundle: .module, comment: "Transform handles: VoiceOver action")) { nudge(x: -grid) }
        .accessibilityAction(named: Text("Move Right", bundle: .module, comment: "Transform handles: VoiceOver action")) { nudge(x: grid) }
        .accessibilityAction(named: Text("Move Back", bundle: .module, comment: "Transform handles: VoiceOver action")) { nudge(y: -grid) }
        .accessibilityAction(named: Text("Move Forward", bundle: .module, comment: "Transform handles: VoiceOver action")) { nudge(y: grid) }
        .accessibilityAction(named: Text("Turn Left 15°", bundle: .module, comment: "Transform handles: VoiceOver action")) { part.rotation -= 15 }
        .accessibilityAction(named: Text("Turn Right 15°", bundle: .module, comment: "Transform handles: VoiceOver action")) { part.rotation += 15 }
        .accessibilityAction(named: Text("Larger", bundle: .module, comment: "Transform handles: VoiceOver action")) { part.scale = min(3, part.scale + 0.05) }
        .accessibilityAction(named: Text("Smaller", bundle: .module, comment: "Transform handles: VoiceOver action")) { part.scale = max(0.25, part.scale - 0.05) }
    }

    private static let space = "TransformHandles.plate"

    /// Changes each time a snapped value steps, for the haptic.
    private var stepKey: [Int] {
        [Int((part.center.x / grid).rounded()), Int((part.center.y / grid).rounded()), Int((part.rotation / 15).rounded()),
         Int((part.scale * 20).rounded())]
    }

    private var ringRadius: Double {
        let reach: Double = part.footprint.map { hypot($0.x - part.center.x, $0.y - part.center.y) }.max() ?? 18
        return reach + 12
    }

    /// The rotate handle: on the ring, in front of the part, turning with it.
    private var knob: CGPoint {
        let angle = (part.rotation + 90) * .pi / 180
        return CGPoint(x: part.center.x + cos(angle) * ringRadius, y: part.center.y + sin(angle) * ringRadius)
    }

    private var lineWidth: Double { contrast == .increased ? 2.5 : 1.5 }

    private func outline(_ projection: PlateProjection) -> some View {
        var path = Path()
        path.addLines(part.footprint.map(projection.point))
        path.closeSubpath()
        return ZStack {
            path.stroke(.black.opacity(0.5), style: StrokeStyle(lineWidth: lineWidth + 2.5, lineJoin: .round))
            path.stroke(.white, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round, dash: [6, 4]))
        }
        .allowsHitTesting(false)
    }

    private func ring(_ projection: PlateProjection) -> some View {
        var path = Path()
        path.addLines((0...48).map { step in
            let angle = Double(step) / 48 * 2 * .pi
            return projection.point(CGPoint(x: part.center.x + cos(angle) * ringRadius, y: part.center.y + sin(angle) * ringRadius))
        })
        return ZStack {
            path.stroke(.black.opacity(0.4), lineWidth: lineWidth + 2.5)
            path.stroke(.white.opacity(active == .rotate ? 1 : 0.75), lineWidth: lineWidth)
            if snapping, active == .rotate {
                ForEach(0..<24, id: \.self) { step in
                    let angle = Double(step) * 15 * .pi / 180
                    let inner = projection.point(CGPoint(x: part.center.x + cos(angle) * (ringRadius - 4),
                                                         y: part.center.y + sin(angle) * (ringRadius - 4)))
                    let outer = projection.point(CGPoint(x: part.center.x + cos(angle) * (ringRadius + 4),
                                                         y: part.center.y + sin(angle) * (ringRadius + 4)))
                    Path { $0.move(to: inner); $0.addLine(to: outer) }.stroke(.white, lineWidth: 1)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func handle(_ tool: TransformTool) -> some View {
        // A handle keeps its size: its symbol grows no further than the first accessibility size.
        Image(systemName: tool.systemImage)
            .font(.subheadline.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
            .glassEffect(active == tool ? .regular.tint(tintColor).interactive() : .regular.interactive(), in: .circle)
            .contentShape(.circle)
            .scaleEffect(active == tool ? 1.12 : 1)
            .accessibilityHidden(true)
    }

    private func snap(_ value: Double, _ step: Double) -> Double { snapping ? (value / step).rounded() * step : value }

    private func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, 0), plate.width), y: min(max(point.y, 0), plate.height))
    }

    private func nudge(x: Double = 0, y: Double = 0) {
        part.center = clamped(CGPoint(x: snap(part.center.x + x, grid), y: snap(part.center.y + y, grid)))
    }

    private func begin(_ tool: TransformTool) {
        if start == nil {
            start = part
            active = tool
        }
    }

    private func end() {
        start = nil
        active = nil
    }

    private func moveGesture(_ projection: PlateProjection) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { value in
                begin(.move)
                guard let start else { return }
                let origin = projection.point(start.center)
                let moved = projection.millimeters(at: CGPoint(x: origin.x + value.translation.width, y: origin.y + value.translation.height))
                part.center = clamped(CGPoint(x: snap(moved.x, grid), y: snap(moved.y, grid)))
            }
            .onEnded { _ in end() }
    }

    private func rotateGesture(_ projection: PlateProjection) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { value in
                begin(.rotate)
                let at = projection.millimeters(at: value.location)
                let angle = atan2(at.y - part.center.y, at.x - part.center.x) * 180 / .pi - 90
                part.rotation = snap(angle, 15)
            }
            .onEnded { _ in end() }
    }

    private func scaleGesture(_ projection: PlateProjection) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { value in
                begin(.scale)
                guard let start else { return }
                let corner = start.footprint[2]
                let from = hypot(corner.x - start.center.x, corner.y - start.center.y)
                let at = projection.millimeters(at: value.location)
                let to = hypot(at.x - start.center.x, at.y - start.center.y)
                part.scale = min(3, max(0.25, snap(start.scale * to / max(1, from), 0.05)))
            }
            .onEnded { _ in end() }
    }
}

#Preview("Transform handles") {
    @Previewable @State var part = PlatePart.samples[0]
    ZStack {
        BuildPlate(parts: [part, PlatePart.samples[1]], selection: part.id)
        TransformHandles(part: $part) { part, _ in Text(verbatim: "X \(Int(part.center.x)) · Y \(Int(part.center.y))") }
    }
    .frame(height: 360)
}
