// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The hands-on layer over the camera, media and the plate (forge `00-phase-0.md`, "Overlay
// controls"). Every gesture here has a button or a VoiceOver action that does the same.

/// A switch in a camera's HUD (flash, grid, units) drawn as a glass circle that fills with the
/// tint, and fills its symbol, while it's on. VoiceOver reads it as a switch, with its state.
public struct HUDToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        let button = Button { configuration.isOn.toggle() } label: {
            configuration.label
                .labelStyle(.iconOnly)
                .symbolVariant(configuration.isOn ? .fill : .none)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? Text("On", bundle: .module, comment: "HUD toggle: VoiceOver state")
                                               : Text("Off", bundle: .module, comment: "HUD toggle: VoiceOver state"))
        .sensoryFeedback(.selection, trigger: configuration.isOn)
        return Group {
            if configuration.isOn { button.buttonStyle(.glassProminent) } else { button.buttonStyle(.glass) }
        }
    }
}

public extension ToggleStyle where Self == HUDToggleStyle {
    /// A glass circle over media that fills while it's on.
    static var hud: HUDToggleStyle { HUDToggleStyle() }
}

// MARK: - Zoom dial

/// The camera's zoom: stops (0.5×, 1×, 2×) as glass circle buttons you tap, which become a dial when you
/// drag across them, for any zoom in between; it folds back into the stops a moment after you
/// let go. A haptic ticks as the dial turns and clicks at each stop. VoiceOver adjusts it a notch
/// at a time and offers each stop as an action.
public struct ZoomDial: View {
    @Binding private var zoom: Double
    private let stops: [Double]
    private let range: ClosedRange<Double>
    @State private var turning = false
    @State private var startZoom: Double?
    @State private var lastTouch = 0
    @Environment(\.forgeMotion) private var motion
    @Environment(\.locale) private var locale

    /// Points of drag per doubling of the zoom.
    private static let octave = 110.0

    public init(zoom: Binding<Double>, stops: [Double] = [0.5, 1, 2], range: ClosedRange<Double> = 0.5...6) {
        _zoom = zoom
        self.stops = stops
        self.range = range
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            if turning {
                dial.transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .bottom)))
            } else {
                buttons.transition(.opacity)
            }
        }
        .frame(minHeight: Tokens.Size.hitTarget + Tokens.Spacing.s)
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: Tokens.Spacing.s)
            .onChanged { value in
                let start = startZoom ?? zoom
                startZoom = start
                if !turning { withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.quick))) { turning = true } }
                zoom = min(max(start * pow(2, -value.translation.width / Self.octave), range.lowerBound), range.upperBound)
            }
            .onEnded { _ in
                startZoom = nil
                lastTouch += 1
            })
        .task(id: lastTouch) {
            guard turning else { return }
            try? await Task.sleep(for: .seconds(max(0.6, motion.duration(1.4))))
            withAnimation(motion.resolve(.forge())) { turning = false }
        }
        .sensoryFeedback(.selection, trigger: Int((log2(zoom) * 8).rounded()))
        .sensoryFeedback(.impact(weight: .medium), trigger: stopIndex)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Zoom", bundle: .module, comment: "Zoom dial: VoiceOver name"))
        .accessibilityValue(Text(label(zoom)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: zoom = min(range.upperBound, (zoom * 1.1 * 10).rounded() / 10)
            case .decrement: zoom = max(range.lowerBound, (zoom / 1.1 * 10).rounded() / 10)
            @unknown default: break
            }
        }
        .accessibilityActions {
            ForEach(stops, id: \.self) { stop in
                Button(label(stop)) { zoom = stop }
            }
        }
    }

    /// The stop the zoom sits on, if it sits on one.
    private var stopIndex: Int? { stops.firstIndex { abs($0 - zoom) < 0.02 } }

    /// The stop that shows the current zoom: the highest at or below it.
    private var currentStop: Double { stops.last { $0 <= zoom + 0.001 } ?? stops[0] }

    private func label(_ value: Double) -> String {
        let digits = value < 1 || value.truncatingRemainder(dividingBy: 1) > 0.05 ? 1 : 0
        return value.formatted(.number.precision(.fractionLength(digits)).locale(locale)) + "×"
    }

    /// The stops as glass circle buttons in one container; the current one names the zoom
    /// exactly, in the tint, and the others drop their ×, as Camera's do.
    private var buttons: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            HStack(spacing: Tokens.Spacing.xs) {
                ForEach(stops, id: \.self) { stop in
                    let current = stop == currentStop
                    Button {
                        withAnimation(motion.resolve(.forge())) { zoom = stop }
                    } label: {
                        Text(current ? label(zoom) : label(stop).replacingOccurrences(of: "×", with: ""))
                            .textRole(.number)
                            .font(current ? .caption.weight(.bold) : .caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(current ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                            .contentTransition(.numericText(value: zoom))
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private var dial: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Text(label(zoom))
                .textRole(.number)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.tint)
                .padding(.horizontal, Tokens.Spacing.s)
                .padding(.vertical, Tokens.Spacing.xxs)
                .background(.black.opacity(0.6), in: .capsule)
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height * 2.6)
                let radius = size.height * 2.3
                let perOctave = 0.36
                let current = log2(zoom)
                var value = range.lowerBound
                while value <= range.upperBound + 0.001 {
                    let angle = (log2(value) - current) * perOctave
                    if abs(angle) < .pi / 2.6 {
                        let major = stops.contains { abs($0 - value) < 0.001 }
                        let inner = radius - (major ? size.height * 0.34 : size.height * 0.18)
                        let fade = 1 - abs(angle) / (.pi / 2.6)
                        context.stroke(Path { path in
                            path.move(to: CGPoint(x: center.x + sin(angle) * inner, y: center.y - cos(angle) * inner))
                            path.addLine(to: CGPoint(x: center.x + sin(angle) * radius, y: center.y - cos(angle) * radius))
                        }, with: .color(.white.opacity(major ? fade : fade * 0.6)), lineWidth: major ? 2 : 1)
                        if major {
                            let at = CGPoint(x: center.x + sin(angle) * (inner - size.height * 0.2),
                                             y: center.y - cos(angle) * (inner - size.height * 0.2))
                            context.draw(Text(verbatim: label(value)).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(fade)), at: at)
                        }
                    }
                    value = (value * pow(2, 1.0 / 8) * 100).rounded() / 100
                }
                context.stroke(Path { path in
                    path.move(to: CGPoint(x: center.x, y: center.y - radius - 2))
                    path.addLine(to: CGPoint(x: center.x, y: center.y - radius + size.height * 0.44))
                }, with: .style(.tint), lineWidth: 2.5)
            }
            .frame(height: Tokens.Size.hitTarget * 1.3)
            .background(
                Ellipse().fill(.black.opacity(0.55)).scaleEffect(x: 1.1, y: 2.4, anchor: .bottom).offset(y: Tokens.Size.hitTarget)
            )
            .clipped()
        }
        .frame(maxWidth: Tokens.Size.inspectorWidth)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Focus and exposure

/// Tap the picture to set focus there; drag up or down anywhere to brighten or darken it. A
/// focus square marks the point and a sun on a line beside it shows the exposure, both outlined
/// so they read over any picture; they dim a moment after you stop. The caller applies the
/// exposure to its picture (`exposureAdjusted(_:)`). VoiceOver adjusts exposure and offers
/// Focus in the Center and Reset Exposure.
public struct FocusExposureOverlay: View {
    @Binding private var focus: UnitPoint?
    @Binding private var exposure: Double
    @State private var dragStart: Double?
    @State private var resting = false
    @State private var touches = 0
    @Environment(\.forgeMotion) private var motion
    @Environment(\.locale) private var locale

    /// Exposure, in stops either way.
    public static let range = -2.0...2.0
    /// Points of drag per stop.
    private static let stopDistance = 90.0

    public init(focus: Binding<UnitPoint?>, exposure: Binding<Double>) {
        _focus = focus
        _exposure = exposure
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(.rect)
                if let focus {
                    marks
                        .position(x: focus.x * proxy.size.width, y: focus.y * proxy.size.height)
                        .opacity(resting ? 0.45 : 1)
                        .transition(.scale(scale: 1.4).combined(with: .opacity))
                }
            }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if hypot(value.translation.width, value.translation.height) > Tokens.Spacing.s {
                        let start = dragStart ?? exposure
                        dragStart = start
                        if focus == nil { focus = .center }
                        exposure = min(max(start - value.translation.height / Self.stopDistance, Self.range.lowerBound), Self.range.upperBound)
                        resting = false
                    }
                }
                .onEnded { value in
                    if dragStart == nil {
                        withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.quick))) {
                            focus = UnitPoint(x: value.location.x / max(1, proxy.size.width), y: value.location.y / max(1, proxy.size.height))
                            exposure = 0
                        }
                    }
                    dragStart = nil
                    resting = false
                    touches += 1
                })
        }
        .task(id: touches) {
            guard focus != nil else { return }
            try? await Task.sleep(for: .seconds(max(1, motion.duration(2))))
            withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) { resting = true }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: abs(exposure) < 0.05)
        .sensoryFeedback(.selection, trigger: touches)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Exposure", bundle: .module, comment: "Focus and exposure: VoiceOver name"))
        .accessibilityValue(Text(verbatim: stops(exposure)))
        .accessibilityHint(Text("Tap the picture to focus; drag up or down to brighten or darken it.", bundle: .module,
                                comment: "Focus and exposure: VoiceOver hint"))
        .accessibilityAdjustableAction { direction in
            if focus == nil { focus = .center }
            switch direction {
            case .increment: exposure = min(Self.range.upperBound, exposure + 0.3)
            case .decrement: exposure = max(Self.range.lowerBound, exposure - 0.3)
            @unknown default: break
            }
        }
        .accessibilityAction(named: Text("Focus in the Center", bundle: .module, comment: "Focus and exposure: VoiceOver action")) {
            focus = .center
        }
        .accessibilityAction(named: Text("Reset Exposure", bundle: .module, comment: "Focus and exposure: VoiceOver action")) {
            exposure = 0
        }
    }

    private func stops(_ value: Double) -> String {
        (value >= 0 ? "+" : "") + value.formatted(.number.precision(.fractionLength(1)).locale(locale)) + " EV"
    }

    private var marks: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Reticle(.focus).frame(width: Tokens.Size.hitTarget * 1.6, height: Tokens.Size.hitTarget * 1.6)
            ZStack {
                Capsule().fill(.white).frame(width: 1.5).shadow(color: .black.opacity(0.6), radius: 1)
                Image(systemName: "sun.max.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.7), radius: 1.5)
                    .offset(y: -exposure / (Self.range.upperBound - Self.range.lowerBound) * Tokens.Size.hitTarget * 1.6)
            }
            .frame(height: Tokens.Size.hitTarget * 1.8)
        }
        .padding(.leading, Tokens.Spacing.xl + Tokens.Spacing.s)
        .allowsHitTesting(false)
    }
}

public extension View {
    /// Brightens or darkens a picture by exposure stops, as `FocusExposureOverlay` sets them.
    func exposureAdjusted(_ stops: Double) -> some View {
        brightness(stops * 0.11).contrast(1 + abs(stops) * 0.04)
    }
}

// MARK: - Scrubber over media

/// A timeline over media, for a time-lapse or a camera's recent history: a strip of thumbnails
/// under a playhead, the frame under the playhead enlarged above it with its time, and Live at
/// the end for a live camera. Drag along the strip to scrub; VoiceOver steps a frame at a time.
public struct ThumbnailScrubber<Thumbnail: View>: View {
    @Binding private var position: Double
    private let count: Int
    private let isLive: Bool
    private let time: (Double) -> Text
    private let thumbnail: (Int) -> Thumbnail
    @State private var scrubbing = false
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - position: 0 at the first frame, 1 at the last (live, for a live camera).
    ///   - time: the words for a position: "14:02" or "3 min ago".
    public init(position: Binding<Double>, count: Int, isLive: Bool = false, time: @escaping (Double) -> Text,
                @ViewBuilder thumbnail: @escaping (Int) -> Thumbnail) {
        _position = position
        self.count = max(2, count)
        self.isLive = isLive
        self.time = time
        self.thumbnail = thumbnail
    }

    private var index: Int { min(count - 1, Int(position * Double(count - 1) + 0.5)) }
    private var atLive: Bool { isLive && position > 0.995 }

    public var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            strip
            if isLive {
                Button { withAnimation(motion.resolve(.forge())) { position = 1 } } label: {
                    if atLive {
                        LiveMark()
                    } else {
                        Label { Text("Go Live", bundle: .module, comment: "Scrubber: jump back to the live picture") }
                            icon: { Image(systemName: "forward.end.fill") }
                            .labelStyle(.iconOnly)
                    }
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .disabled(atLive)
            }
        }
        .padding(Tokens.Spacing.s)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.xl))
        .sensoryFeedback(.selection, trigger: index)
    }

    private var strip: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let x = position * width
            ZStack(alignment: .leading) {
                HStack(spacing: 1) {
                    ForEach(0..<count, id: \.self) { frame in
                        thumbnail(frame)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                    }
                }
                .clipShape(.rect(cornerRadius: Tokens.Radius.s))
                Capsule()
                    .fill(.white)
                    .frame(width: 3, height: proxy.size.height + Tokens.Spacing.s)
                    .shadow(color: .black.opacity(0.6), radius: 1.5)
                    .position(x: x, y: proxy.size.height / 2)
                if scrubbing {
                    VStack(spacing: Tokens.Spacing.xxs) {
                        thumbnail(index)
                            .frame(width: Tokens.Size.thumbnail * 2.4, height: Tokens.Size.thumbnail * 1.6)
                            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                            .overlay { RoundedRectangle(cornerRadius: Tokens.Radius.m).strokeBorder(.white, lineWidth: 2) }
                            .shadow(color: .black.opacity(0.4), radius: Tokens.Spacing.s)
                        OverlayCapsule(time(position))
                    }
                    .position(x: min(max(x, Tokens.Size.thumbnail * 1.2), width - Tokens.Size.thumbnail * 1.2),
                              y: -Tokens.Size.thumbnail * 1.2)
                    .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .bottom)))
                    .allowsHitTesting(false)
                }
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !scrubbing { withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.quick))) { scrubbing = true } }
                    position = min(max(value.location.x / max(1, width), 0), 1)
                }
                .onEnded { _ in
                    withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.quick))) { scrubbing = false }
                })
        }
        .frame(height: Tokens.Size.thumbnail)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Timeline", bundle: .module, comment: "Scrubber: VoiceOver name"))
        .accessibilityValue(time(position))
        .accessibilityAdjustableAction { direction in
            let step = 1 / Double(count - 1)
            switch direction {
            case .increment: position = min(1, position + step)
            case .decrement: position = max(0, position - step)
            @unknown default: break
            }
        }
    }
}

#Preview("Media controls") {
    @Previewable @State var zoom = 1.0
    @Previewable @State var flash = false
    @Previewable @State var focus: UnitPoint?
    @Previewable @State var exposure = 0.0
    @Previewable @State var position = 1.0
    PrintFeed()
        .exposureAdjusted(exposure)
        .overlay { FocusExposureOverlay(focus: $focus, exposure: $exposure) }
        .overlay(alignment: .topTrailing) {
            Toggle(isOn: $flash) { Label(String(localized: "Flash"), systemImage: "bolt") }.toggleStyle(.hud).padding()
        }
        .overlay(alignment: .bottom) {
            VStack {
                ZoomDial(zoom: $zoom)
                ThumbnailScrubber(position: $position, count: 10, isLive: true, time: { Text(verbatim: "\(Int($0 * 100))") }) { frame in
                    PrintFeed(moment: Double(frame) * 8, showsTimestamp: false)
                }
            }
            .padding()
        }
}
