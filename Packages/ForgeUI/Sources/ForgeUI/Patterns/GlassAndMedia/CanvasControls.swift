// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A tool on a canvas palette, as plain values.
public struct CanvasTool: Identifiable, Sendable, Hashable {
    public let id: String
    public let title: Text
    public let systemImage: String

    public init(id: String, title: Text, systemImage: String) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }

    public static func == (a: CanvasTool, b: CanvasTool) -> Bool { a.id == b.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A floating glass palette of tools over a canvas (the plate's tools): one glass capsule, the
/// current tool on a disc of the tint that slides between tools. With a grabber, a drag moves the
/// palette to the canvas's other side, and an accessibility action does the same.
public struct GlassToolPalette: View {
    private let tools: [CanvasTool]
    @Binding private var selection: String
    private let axis: Axis
    private let dock: Binding<HorizontalEdge>?
    @Namespace private var marker
    @State private var drag: CGFloat = 0
    @Environment(\.forgeMotion) private var motion

    /// - Parameter dock: the side the palette sits on; give it to show the grabber that moves it.
    public init(tools: [CanvasTool], selection: Binding<String>, axis: Axis = .vertical, dock: Binding<HorizontalEdge>? = nil) {
        self.tools = tools
        _selection = selection
        self.axis = axis
        self.dock = dock
    }

    public var body: some View {
        let stack = axis == .vertical ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.xxs))
                                      : AnyLayout(HStackLayout(spacing: Tokens.Spacing.xxs))
        stack {
            if dock != nil { grabber }
            ForEach(tools) { tool in
                Button { selection = tool.id } label: {
                    Image(systemName: tool.systemImage)
                        .symbolVariant(selection == tool.id ? .fill : .none)
                        .font(.body.weight(.medium))
                        .foregroundStyle(selection == tool.id ? AnyShapeStyle(Color(Tokens.Color.onAccent)) : AnyShapeStyle(.primary))
                        .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                        .background {
                            if selection == tool.id {
                                Circle().fill(.tint).matchedGeometryEffect(id: "marker", in: marker)
                            }
                        }
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tool.title)
                .accessibilityAddTraits(selection == tool.id ? .isSelected : [])
                .help(tool.title)
            }
        }
        .padding(Tokens.Spacing.xs)
        .glassEffect(.regular.interactive(), in: .capsule)
        .offset(x: drag)
        .paced(.forge(), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityActions {
            if let dock {
                Button {
                    dock.wrappedValue = dock.wrappedValue == .leading ? .trailing : .leading
                } label: {
                    Text("Move to Other Side", bundle: .module, comment: "Tool palette: VoiceOver action that docks it on the canvas's other side")
                }
            }
        }
    }

    private var grabber: some View {
        Capsule()
            .fill(.secondary)
            .frame(width: axis == .vertical ? Tokens.Spacing.l : Tokens.Spacing.xs,
                   height: axis == .vertical ? Tokens.Spacing.xs : Tokens.Spacing.l)
            .frame(width: Tokens.Size.hitTarget, height: Tokens.Spacing.xl)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 4)
                .onChanged { drag = $0.translation.width }
                .onEnded { value in
                    let crossed = abs(value.predictedEndTranslation.width) > Tokens.Size.hitTarget * 2
                    withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) {
                        if crossed, let dock {
                            dock.wrappedValue = value.translation.width > 0 ? .trailing : .leading
                        }
                        drag = 0
                    }
                })
            .accessibilityHidden(true)
    }
}

/// Related actions joined into one glass capsule (undo and redo, zoom in and out), each a 44 pt
/// target. Pass `Button`s with labels; they show as their symbols.
public struct GlassButtonGroup<Content: View>: View {
    private let axis: Axis
    private let content: Content

    public init(axis: Axis = .horizontal, @ViewBuilder content: () -> Content) {
        self.axis = axis
        self.content = content()
    }

    public var body: some View {
        let stack = axis == .vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        stack { content }
            .labelStyle(.iconOnly)
            .buttonStyle(GroupedGlassButtonStyle())
            .padding(Tokens.Spacing.xxs)
            .glassEffect(.regular.interactive(), in: .capsule)
    }
}

private struct GroupedGlassButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? 0.5 : 1) : 0.35)
    }
}

/// A mode, as plain values, for `FloatingModeSwitch`.
public struct CanvasMode<Value: Hashable & Sendable>: Identifiable, Sendable {
    public let value: Value
    public let title: Text
    public let systemImage: String
    public var id: Value { value }

    public init(_ value: Value, title: Text, systemImage: String) {
        self.value = value
        self.title = title
        self.systemImage = systemImage
    }
}

/// A segmented control floating over a canvas as its mode switch (Arrange, Paint, Preview): the
/// system's segmented picker on a glass capsule, so it reads over anything the canvas shows.
public struct FloatingModeSwitch<Value: Hashable & Sendable>: View {
    private let title: Text
    private let modes: [CanvasMode<Value>]
    @Binding private var selection: Value
    private let showsTitles: Bool

    /// - Parameter showsTitles: words and symbols, or symbols alone where room is short.
    public init(_ title: Text, modes: [CanvasMode<Value>], selection: Binding<Value>, showsTitles: Bool = true) {
        self.title = title
        self.modes = modes
        _selection = selection
        self.showsTitles = showsTitles
    }

    public var body: some View {
        Picker(selection: $selection) {
            ForEach(modes) { mode in
                Group {
                    if showsTitles { Label { mode.title } icon: { Image(systemName: mode.systemImage) } }
                    else { Label { mode.title } icon: { Image(systemName: mode.systemImage) }.labelStyle(.iconOnly) }
                }
                .tag(mode.value)
            }
        } label: { title }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .padding(Tokens.Spacing.xs)
        .glassEffect(.regular, in: .capsule)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

public extension View {
    /// A horizontal swipe on the canvas moves to the next or previous mode, as Camera's mode
    /// strip does. The mode switch itself is the button that does the same.
    func swipesBetweenModes<Value: Hashable>(_ values: [Value], selection: Binding<Value>) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: Tokens.Spacing.xl).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) * 1.5,
                  let index = values.firstIndex(of: selection.wrappedValue) else { return }
            let next = index + (value.translation.width < 0 ? 1 : -1)
            if values.indices.contains(next) { selection.wrappedValue = values[next] }
        })
    }
}

/// A layer scrubber over the G-code preview: the system's slider with a tick every few layers
/// and at each marked layer (a pause, a color change), a value bubble over the thumb while it's
/// dragged or playing, step buttons for one layer at a time, and Play. A haptic ticks at each
/// tick mark. VoiceOver adjusts it like any slider and reads the bubble's words.
public struct LayerScrubber: View {
    @Binding private var layer: Int
    private let layers: Int
    private let marks: [Int]
    private let isPlaying: Binding<Bool>?
    private let describe: (Int) -> Text
    @State private var editing = false
    @Environment(\.forgeMotion) private var motion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - marks: layers to tick and label, such as a filament change.
    ///   - isPlaying: shows Play and Pause when given.
    ///   - describe: the bubble's words for a layer: "Layer 128 · 25.6 mm".
    public init(layer: Binding<Int>, layers: Int, marks: [Int] = [], isPlaying: Binding<Bool>? = nil,
                describe: @escaping (Int) -> Text) {
        _layer = layer
        self.layers = max(2, layers)
        self.marks = marks
        self.isPlaying = isPlaying
        self.describe = describe
    }

    private var step: Int {
        let raw = Double(layers) / 10
        let magnitude = pow(10, floor(log10(max(1, raw))))
        return Int(([1.0, 2, 5, 10].first { $0 * magnitude >= raw } ?? 10) * magnitude)
    }

    private var tickSet: Set<Double> {
        Set(stride(from: step, to: layers, by: step).map(Double.init) + marks.map(Double.init))
    }

    private var showsBubble: Bool { editing || (isPlaying?.wrappedValue ?? false) }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.s))
                                                  : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
        layout {
            if let isPlaying {
                Button {
                    isPlaying.wrappedValue.toggle()
                } label: {
                    Label { isPlaying.wrappedValue ? Text("Pause", bundle: .module, comment: "Layer scrubber: stop playing the layers")
                                                   : Text("Play", bundle: .module, comment: "Layer scrubber: play through the layers") }
                        icon: { Image(systemName: isPlaying.wrappedValue ? "pause.fill" : "play.fill").contentTransition(.symbolEffect(.replace)) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
            }
            slider
            GlassButtonGroup {
                Button { layer = max(1, layer - 1) } label: {
                    Label { Text("Previous Layer", bundle: .module, comment: "Layer scrubber: one layer down") } icon: { Image(systemName: "chevron.down") }
                }
                .disabled(layer <= 1)
                Button { layer = min(layers, layer + 1) } label: {
                    Label { Text("Next Layer", bundle: .module, comment: "Layer scrubber: one layer up") } icon: { Image(systemName: "chevron.up") }
                }
                .disabled(layer >= layers)
            }
        }
        .padding(Tokens.Spacing.s)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.xl))
        .sensoryFeedback(.selection, trigger: layer / step)
        .sensoryFeedback(.impact(weight: .light), trigger: marks.contains(layer) ? layer : 0)
    }

    private var slider: some View {
        let ticks = tickSet
        return Slider(value: Binding(get: { Double(layer) }, set: { layer = Int($0.rounded()) }),
               in: 1...Double(layers), step: 1) {
            Text("Layer", bundle: .module, comment: "Layer scrubber: the slider's name")
        } tick: { value in
            ticks.contains(value) ? SliderTick(value) : nil
        } onEditingChanged: { editing = $0 }
        .accessibilityValue(describe(layer))
        .overlay(alignment: .topLeading) {
            GeometryReader { proxy in
                let fraction = Double(layer - 1) / Double(layers - 1)
                bubble
                    .fixedSize()
                    .position(x: min(max(fraction * proxy.size.width, Tokens.Spacing.xxxl), proxy.size.width - Tokens.Spacing.xxxl),
                              y: -Tokens.Spacing.l)
                    .opacity(showsBubble ? 1 : 0)
                    .scaleEffect(showsBubble || motion.reduced ? 1 : 0.6, anchor: .bottom)
                    .paced(.forge(duration: Tokens.Motion.Duration.quick), value: showsBubble)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var bubble: some View {
        describe(layer)
            .textRole(.number)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, Tokens.Spacing.s)
            .padding(.vertical, Tokens.Spacing.xs)
            .glassEffect(.regular, in: .capsule)
            .contentTransition(.numericText(value: Double(layer)))
    }
}

#Preview("Canvas controls") {
    @Previewable @State var tool = "move"
    @Previewable @State var mode = 0
    @Previewable @State var layer = 128
    @Previewable @State var dock = HorizontalEdge.leading
    BuildPlate()
        .overlay(alignment: dock == .leading ? .leading : .trailing) {
            GlassToolPalette(tools: [CanvasTool(id: "move", title: Text(verbatim: "Move"), systemImage: "arrow.up.and.down.and.arrow.left.and.right"),
                                     CanvasTool(id: "rotate", title: Text(verbatim: "Rotate"), systemImage: "rotate.3d"),
                                     CanvasTool(id: "scale", title: Text(verbatim: "Scale"), systemImage: "arrow.up.left.and.arrow.down.right")],
                             selection: $tool, dock: $dock)
                .padding()
        }
        .overlay(alignment: .top) {
            FloatingModeSwitch(Text(verbatim: "Mode"), modes: [CanvasMode(0, title: Text(verbatim: "Arrange"), systemImage: "square.on.square"),
                                                               CanvasMode(1, title: Text(verbatim: "Preview"), systemImage: "eye")],
                               selection: $mode)
                .padding()
        }
        .overlay(alignment: .bottom) {
            LayerScrubber(layer: $layer, layers: 300, marks: [180]) { Text(verbatim: "Layer \($0)") }.padding()
        }
}
