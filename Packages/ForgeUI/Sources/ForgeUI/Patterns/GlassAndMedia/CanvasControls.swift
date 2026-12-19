// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A floating glass palette of tools over a canvas (the plate's tools): each tool is a glass
/// circle button, the current one's glass tinted, together in one glass container so they read
/// as one palette. With a grabber, a
/// drag moves the palette to the canvas's other side, and an accessibility action does the same.
///
/// Like a `Picker`, it takes the tools as content, each a `Label` with a `.tag` of the
/// selection's type; the palette shows their symbols. Give each its `.help` for the pointer.
public struct GlassToolPalette<ID: Hashable & Sendable, Content: View>: View {
    private let content: Content
    @Binding private var selection: ID
    private let axis: Axis
    private let dock: Binding<HorizontalEdge>?
    @State private var drag: CGFloat = 0
    @Environment(\.forgeMotion) private var motion
    @Environment(\.tintColor) private var tintColor
    @Environment(\.isEnabled) private var isEnabled

    /// - Parameter dock: the side the palette sits on; give it to show the grabber that moves it.
    public init(selection: Binding<ID>, axis: Axis = .vertical, dock: Binding<HorizontalEdge>? = nil,
                @ViewBuilder content: () -> Content) {
        self.content = content()
        _selection = selection
        self.axis = axis
        self.dock = dock
    }

    public var body: some View {
        let stack = axis == .vertical ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.xs))
                                      : AnyLayout(HStackLayout(spacing: Tokens.Spacing.xs))
        GlassEffectContainer(spacing: Tokens.Spacing.l) {
            stack {
                if dock != nil { grabber }
                ForEach(subviews: content) { tool in
                    let id = tool.containerValues.tag(for: ID.self)
                    let current = id == selection
                    // Disabled, no tool is marked and the symbols dim to the secondary level, as the
                    // plain buttons beside the palette (undo and redo) do: a glass button keeps any
                    // foreground it's given, so the dimming has to be said.
                    let marked = current && isEnabled
                    Button { if let id { selection = id } } label: {
                        tool
                            .labelStyle(.iconOnly)
                            .symbolVariant(current ? .fill : .none)
                    }
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .foregroundStyle(marked ? AnyShapeStyle(.white) : isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .buttonStyle(.glass(marked ? .regular.tint(tintColor).interactive() : .regular.interactive()))
                    .accessibilityAddTraits(current ? .isSelected : [])
                    .accessibilityShowsLargeContentViewer()
                }
            }
        }
        // The tools keep their size, as iOS's own bars do: their symbols grow no further than the
        // first accessibility size, and a long press shows the large content viewer.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
                    withAnimation(motion.resolveMovement(.forge(duration: Tokens.Motion.Duration.slow))) {
                        if crossed, let dock {
                            dock.wrappedValue = value.translation.width > 0 ? .trailing : .leading
                        }
                        drag = 0
                    }
                })
            .accessibilityHidden(true)
    }
}

/// Related actions joined into one glass capsule (undo and redo, zoom in and out): a native
/// `ControlGroup`, so VoiceOver and the system treat them as one group, drawn by
/// `GlassControlGroupStyle`. Pass `Button`s with labels; they show as their symbols, each a
/// 44 pt target.
public struct GlassButtonGroup<Content: View>: View {
    private let axis: Axis
    private let content: Content

    public init(axis: Axis = .horizontal, @ViewBuilder content: () -> Content) {
        self.axis = axis
        self.content = content()
    }

    public var body: some View {
        ControlGroup { content }
            .controlGroupStyle(.glass(axis: axis))
    }
}

/// A segmented control floating over a canvas as its mode switch (Arrange, Paint, Preview): the
/// system's segmented picker on a glass capsule, so it reads over anything the canvas shows.
/// Its content is the picker's: each mode a `Label` with a `.tag`; give the labels
/// `.labelStyle(.iconOnly)` for symbols alone where room is short.
public struct FloatingModeSwitch<Value: Hashable & Sendable, Content: View>: View {
    private let title: Text
    private let content: Content
    @Binding private var selection: Value

    public init(_ title: Text, selection: Binding<Value>, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
        _selection = selection
    }

    public var body: some View {
        Picker(selection: $selection) {
            content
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
/// dragged or playing, step buttons for one layer at a time, and Play. Each is its own glass
/// shape, side by side in one glass container, so they read as one bar without glass on glass.
/// A haptic ticks at each tick mark. VoiceOver adjusts it like any slider and reads the bubble's
/// words.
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
        GlassEffectContainer(spacing: Tokens.Spacing.l) {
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
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityShowsLargeContentViewer()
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
        }
        .sensoryFeedback(.selection, trigger: layer / step)
        .sensoryFeedback(.impact(weight: .light), trigger: layer) { _, new in marks.contains(new) }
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
        .padding(.horizontal, Tokens.Spacing.m)
        .frame(minHeight: Tokens.Size.hitTarget)
        .glassEffect(.regular, in: .capsule)
        .overlay(alignment: .topLeading) {
            GeometryReader { proxy in
                let fraction = Double(layer - 1) / Double(layers - 1)
                // Only there while it shows: opacity doesn't hide a glass shape in a container.
                if showsBubble {
                    bubble
                        .fixedSize()
                        .position(x: min(max(fraction * proxy.size.width, Tokens.Spacing.xxxl), proxy.size.width - Tokens.Spacing.xxxl),
                                  y: -Tokens.Spacing.l)
                        .transition(motion.reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.6, anchor: .bottom)))
                }
            }
            .paced(.forge(duration: Tokens.Motion.Duration.quick), value: showsBubble)
            .padding(.horizontal, Tokens.Spacing.m)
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
            GlassToolPalette(selection: $tool, dock: $dock) {
                Label { Text(verbatim: "Move") } icon: { Image(systemName: "arrow.up.and.down.and.arrow.left.and.right") }.tag("move")
                Label { Text(verbatim: "Rotate") } icon: { Image(systemName: "rotate.3d") }.tag("rotate")
                Label { Text(verbatim: "Scale") } icon: { Image(systemName: "arrow.up.left.and.arrow.down.right") }.tag("scale")
            }
            .padding()
        }
        .overlay(alignment: .top) {
            FloatingModeSwitch(Text(verbatim: "Mode"), selection: $mode) {
                Label { Text(verbatim: "Arrange") } icon: { Image(systemName: "square.on.square") }.tag(0)
                Label { Text(verbatim: "Preview") } icon: { Image(systemName: "eye") }.tag(1)
            }
            .padding()
        }
        .overlay(alignment: .bottom) {
            LayerScrubber(layer: $layer, layers: 300, marks: [180]) { Text(verbatim: "Layer \($0)") }.padding()
        }
}
