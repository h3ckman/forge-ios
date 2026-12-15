// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The control layer over a capture feed (`docs/plans/gallery-capture.md` §2, layer 4): glass
// controls (rule 33) that stay out of the picture's way. Every gesture has a button or a VoiceOver
// action that does the same, and the accent marks only what's selected (rule 48). The zoom dial
// (`ZoomDial`), HUD toggles (`.toggleStyle(.hud)`), the segmented mode switch
// (`FloatingModeSwitch`) and swiping between modes (`swipesBetweenModes`) are the glass and
// media pieces, shared with the printer's camera and the plate.

// MARK: - Shutter

/// The one big target on a capture screen: a `Button` styled as Camera's shutter, so it keeps
/// the button's behavior, accessibility and Magic Tap.
///
/// - Photo (`ShutterButtonStyle`): a tap takes one; the disc dips while pressed, with a firm
///   tap of haptics.
/// - Series (`HoldShutterButtonStyle`): touch and hold to take photos while held, or tap to
///   start and tap to stop (the button way for the hold); the disc becomes a stop square and the
///   ring, a `ProgressView`, fills with progress.
/// - Busy: the disc dims under the system's spinner, or the ring shows `progress`, and the
///   button is disabled.
public struct CaptureShutter: View {
    private enum Mode {
        case photo(() -> Void)
        case series(Binding<Bool>)
    }

    private let title: Text
    private let mode: Mode
    private let progress: Double?
    private let isBusy: Bool
    @State private var taken = 0

    /// A shutter that takes one photo per tap.
    public init(_ title: Text, isBusy: Bool = false, progress: Double? = nil, action: @escaping () -> Void) {
        self.title = title
        mode = .photo(action)
        self.isBusy = isBusy
        self.progress = progress
    }

    /// A shutter that runs a series while held, or between two taps.
    /// - Parameter progress: how far the series is, 0…1, shown in the ring while it runs.
    public init(_ title: Text, isRunning: Binding<Bool>, progress: Double? = nil, isBusy: Bool = false) {
        self.title = title
        mode = .series(isRunning)
        self.isBusy = isBusy
        self.progress = progress
    }

    private var isRunning: Bool {
        if case .series(let running) = mode { return running.wrappedValue }
        return false
    }

    public var body: some View {
        Group {
            switch mode {
            case .photo(let action):
                Button {
                    taken += 1
                    action()
                } label: {
                    label
                }
                .buttonStyle(.shutter(progress: progress, isBusy: isBusy))
            case .series(let running):
                Button {
                    running.wrappedValue.toggle()
                } label: {
                    label
                }
                .buttonStyle(.holdShutter(isRunning: running.wrappedValue, progress: progress, isBusy: isBusy) { holding in
                    running.wrappedValue = holding
                })
                .accessibilityValue(isRunning ? Text("Taking photos", bundle: .module, comment: "Shutter: VoiceOver state while a series runs")
                                              : Text(verbatim: ""))
                .accessibilityHint(Text("Starts or stops taking photos. You can also touch and hold.", bundle: .module,
                                        comment: "Shutter: VoiceOver hint for a series"))
            }
        }
        .disabled(isBusy)
        .accessibilityLabel(title)
        .sensoryFeedback(.impact(weight: .heavy), trigger: taken)
        .sensoryFeedback(trigger: isRunning) { _, running in running ? .start : .stop }
        .magicTapToShoot(activate)
    }

    private var label: some View {
        Label { title } icon: { Image(systemName: "camera") }
    }

    private func activate() {
        guard !isBusy else { return }
        switch mode {
        case .photo(let action):
            taken += 1
            action()
        case .series(let running):
            running.wrappedValue.toggle()
        }
    }
}

/// Camera's shutter as a button style: a white ring around a white disc that dips while
/// pressed. The label isn't drawn, so give the button `.accessibilityLabel` (`CaptureShutter`
/// does). With `progress` the
/// ring shows it; with `isBusy` the disc dims under the system's spinner.
public struct ShutterButtonStyle: ButtonStyle {
    private let progress: Double?
    private let isBusy: Bool

    public init(progress: Double? = nil, isBusy: Bool = false) {
        self.progress = progress
        self.isBusy = isBusy
    }

    public func makeBody(configuration: Configuration) -> some View {
        ShutterFace(isPressed: configuration.isPressed, isRunning: false, progress: progress, isBusy: isBusy)
    }
}

/// The shutter for a series: a tap triggers the button (start or stop), and touching and holding
/// calls `onHold(true)`, then `onHold(false)` on release. A primitive style, because a hold is a
/// second gesture a plain button style can't see; the button's action and accessibility stay.
public struct HoldShutterButtonStyle: PrimitiveButtonStyle {
    private let isRunning: Bool
    private let progress: Double?
    private let isBusy: Bool
    private let onHold: (Bool) -> Void

    public init(isRunning: Bool, progress: Double? = nil, isBusy: Bool = false, onHold: @escaping (Bool) -> Void) {
        self.isRunning = isRunning
        self.progress = progress
        self.isBusy = isBusy
        self.onHold = onHold
    }

    public func makeBody(configuration: Configuration) -> some View {
        SeriesShutter(configuration: configuration, isRunning: isRunning, progress: progress, isBusy: isBusy, onHold: onHold)
    }
}

private struct SeriesShutter: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let isRunning: Bool
    let progress: Double?
    let isBusy: Bool
    let onHold: (Bool) -> Void
    @State private var pressed = false
    @State private var holding = false

    var body: some View {
        ShutterFace(isPressed: pressed, isRunning: isRunning, progress: progress, isBusy: isBusy)
            .onTapGesture { configuration.trigger() }
            .onLongPressGesture(minimumDuration: 0.35) {
                holding = true
                onHold(true)
            } onPressingChanged: { pressing in
                pressed = pressing
                if !pressing && holding {
                    holding = false
                    onHold(false)
                }
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { configuration.trigger() }
    }
}

/// What both shutter styles draw. The ring is a `ProgressView` in the ring style (`RingProgressViewStyle`) while
/// there's progress to show; the spinner is the system's.
private struct ShutterFace: View {
    let isPressed: Bool
    let isRunning: Bool
    let progress: Double?
    let isBusy: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.forgeMotion) private var motion
    @ScaledMetric(relativeTo: .title) private var side: Double = Tokens.Size.hitTarget * 1.65

    var body: some View {
        let ring = max(3, side * 0.055)
        ZStack {
            Circle().strokeBorder(.white.opacity(isRunning || isBusy ? 0.35 : 1), lineWidth: ring)
            if let progress, isRunning || isBusy {
                ProgressView(value: min(max(progress, 0), 1))
                    .progressViewStyle(.ring(tint: .white, lineWidth: ring, track: false))
            }
            RoundedRectangle(cornerRadius: isRunning ? Tokens.Radius.m : side, style: .continuous)
                .fill(.white.opacity(isBusy || !isEnabled ? 0.4 : 1))
                .padding(isRunning ? side * 0.3 : ring + side * 0.05)
                .scaleEffect(isPressed && !motion.reduced ? 0.88 : 1)
            if isBusy && progress == nil {
                ProgressView().controlSize(.large).tint(.black)
            }
        }
        .frame(width: side, height: side)
        .contentShape(.circle)
        .paced(.forge(duration: Tokens.Motion.Duration.quick), value: isPressed)
        .paced(value: isRunning)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore)
    }
}

// MARK: - Mode strip

/// Camera's mode strip: the modes as words in a row that scrolls and snaps, the chosen one
/// centered and in the accent. Tap a mode, swipe the strip, or swipe the feed
/// (`swipesBetweenModes`). The other way to switch modes is `FloatingModeSwitch`, the segmented
/// control on glass; checkpoint 0b picks one.
public struct CaptureModeStrip<Value: Hashable & Sendable>: View {
    private let title: Text
    private let modes: [CanvasMode<Value>]
    @Binding private var selection: Value
    @State private var scrolled: Value?
    @State private var width = 0.0
    @Environment(\.forgeMotion) private var motion
    @ScaledMetric(relativeTo: .footnote) private var itemWidth: Double = Tokens.Size.hitTarget * 2

    public init(_ title: Text, modes: [CanvasMode<Value>], selection: Binding<Value>) {
        self.title = title
        self.modes = modes
        _selection = selection
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(modes) { mode in
                    let selected = mode.value == selection
                    Button {
                        withAnimation(motion.resolve(.forge())) { scrolled = mode.value }
                    } label: {
                        mode.title
                            .textRole(.button)
                            .font(.footnote.weight(selected ? .bold : .semibold))
                            .textCase(.uppercase)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.85)))
                            .shadow(color: .black.opacity(0.5), radius: 2)
                            .frame(width: itemWidth, height: Tokens.Size.hitTarget)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .id(mode.value)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $scrolled, anchor: .center)
        .safeAreaPadding(.horizontal, max(0, (width - itemWidth) / 2))
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.22),
                                   .init(color: .black, location: 0.78), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .frame(height: Tokens.Size.hitTarget)
        .onAppear { scrolled = selection }
        .onChange(of: scrolled) { _, value in
            if let value, value != selection { selection = value }
        }
        .onChange(of: selection) { _, value in
            if scrolled != value { withAnimation(motion.resolve(.forge())) { scrolled = value } }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

// MARK: - Hidden controls

/// More in the HUD: an ellipsis on glass that opens a menu growing from it (rule 19), with
/// sections and toggles inside. With `primaryAction`, a tap does the main thing and a long press
/// opens the menu (`Menu(primaryAction:)`), so the long press is a shortcut, never the only way
/// (rule 43): put the same options in the menu's sections.
public struct CaptureMoreMenu<Content: View>: View {
    private let title: Text
    private let systemImage: String
    private let content: Content
    private let primaryAction: (() -> Void)?

    public init(_ title: Text, systemImage: String = "ellipsis", primaryAction: (() -> Void)? = nil,
                @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
        self.primaryAction = primaryAction
    }

    public var body: some View {
        Group {
            if let primaryAction {
                Menu {
                    content
                } label: {
                    label
                } primaryAction: {
                    primaryAction()
                }
            } else {
                Menu { content } label: { label }
            }
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .environment(\.colorScheme, .dark)
    }

    private var label: some View {
        Label { title } icon: { Image(systemName: systemImage) }
            .labelStyle(.iconOnly)
    }
}

/// The top disclosure, as Camera has it: a `DisclosureGroup` in `CaptureDisclosureGroupStyle`, so it
/// keeps the disclosure's expanded state for VoiceOver. A chevron on glass opens a row of
/// secondary controls (flash, grid, timer…) out of itself and folds them back into it. Toggles
/// inside take the HUD style.
public struct CaptureDisclosure<Content: View>: View {
    private let title: Text
    @Binding private var isExpanded: Bool
    private let content: Content

    public init(_ title: Text, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title
        _isExpanded = isExpanded
        self.content = content()
    }

    public var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            content
        } label: {
            title
        }
        .disclosureGroupStyle(.capture)
    }
}

/// A disclosure group drawn as Camera's top chevron: the chevron and the row it opens share a
/// `GlassEffectContainer`, so the glass morphs rather than popping; with Reduce Motion the row
/// appears and leaves at once. The label is the chevron's accessibility label.
public struct CaptureDisclosureGroupStyle: DisclosureGroupStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        CaptureDisclosureBody(configuration: configuration)
    }
}

private struct CaptureDisclosureBody: View {
    let configuration: DisclosureGroupStyleConfiguration
    @Namespace private var glass
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            VStack(spacing: Tokens.Spacing.s) {
                Button {
                    withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) { configuration.isExpanded.toggle() }
                } label: {
                    Label { configuration.label } icon: { Image(systemName: configuration.isExpanded ? "chevron.up" : "chevron.down") }
                        .labelStyle(.iconOnly)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .glassEffectID("chevron", in: glass)
                .accessibilityValue(configuration.isExpanded ? Text("Expanded", bundle: .module, comment: "Capture disclosure: VoiceOver state")
                                                             : Text("Collapsed", bundle: .module, comment: "Capture disclosure: VoiceOver state"))
                if configuration.isExpanded {
                    HStack(spacing: Tokens.Spacing.s) { configuration.content }
                        .toggleStyle(.hud)
                        .glassEffectID("row", in: glass)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: configuration.isExpanded)
    }
}

// MARK: - Tool tray

/// A tool beside the shutter: Import, Measure, Flip, the goal's own tools.
public struct CaptureTool: Identifiable {
    public let id: String
    public let title: Text
    public let systemImage: String
    public let isSelected: Bool
    public let action: () -> Void

    public init(id: String, title: Text, systemImage: String, isSelected: Bool = false, action: @escaping () -> Void) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.action = action
    }
}

/// The row at the bottom of a capture screen: up to two tools each side of the shutter, as
/// labeled glass circles (Magnifier's), the selected one filled with the accent. In landscape or
/// on iPad beside the feed, a column (`axis: .vertical`). At accessibility text sizes the words
/// under the circles go, and VoiceOver and Large Content Viewer still read them.
public struct CaptureToolTray<Shutter: View, Extra: View>: View {
    private let leading: [CaptureTool]
    private let trailing: [CaptureTool]
    private let axis: Axis
    private let shutter: Shutter
    private let extra: Extra
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameter extra: a view at the very start, such as `LastCaptureButton`.
    public init(leading: [CaptureTool], trailing: [CaptureTool], axis: Axis = .horizontal,
                @ViewBuilder shutter: () -> Shutter, @ViewBuilder extra: () -> Extra = { EmptyView() }) {
        self.leading = Array(leading.prefix(2))
        self.trailing = Array(trailing.prefix(2))
        self.axis = axis
        self.shutter = shutter()
        self.extra = extra()
    }

    public var body: some View {
        let layout = axis == .horizontal ? AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.m))
                                         : AnyLayout(VStackLayout(alignment: .center, spacing: Tokens.Spacing.m))
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            layout {
                extra
                ForEach(leading) { tool($0) }
                Spacer(minLength: Tokens.Spacing.s)
                shutter
                Spacer(minLength: Tokens.Spacing.s)
                ForEach(trailing) { tool($0) }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private func tool(_ tool: CaptureTool) -> some View {
        VStack(spacing: Tokens.Spacing.xxs) {
            Group {
                if tool.isSelected {
                    button(tool).buttonStyle(.glassProminent)
                } else {
                    button(tool).buttonStyle(.glass)
                }
            }
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .accessibilityAddTraits(tool.isSelected ? .isSelected : [])
            if !typeSize.isAccessibilitySize {
                tool.title
                    .textRole(.caption)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(tool.isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .accessibilityHidden(true)
            }
        }
    }

    private func button(_ tool: CaptureTool) -> some View {
        Button(action: tool.action) {
            Label { tool.title } icon: { Image(systemName: tool.systemImage) }
                .labelStyle(.iconOnly)
        }
        .accessibilityShowsLargeContentViewer()
    }
}

/// The latest photo as a small thumbnail beside the shutter, with how many there are. Tapping it
/// opens the review; give it `matchedTransitionSource` so the review zooms out of it. The count
/// rolls as photos arrive.
public struct LastCaptureButton<Thumbnail: View>: View {
    private let title: Text
    private let count: Int
    private let action: () -> Void
    private let thumbnail: Thumbnail

    public init(_ title: Text, count: Int, action: @escaping () -> Void, @ViewBuilder thumbnail: () -> Thumbnail) {
        self.title = title
        self.count = count
        self.action = action
        self.thumbnail = thumbnail()
    }

    public var body: some View {
        Button(action: action) {
            thumbnail
                .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                .overlay { RoundedRectangle(cornerRadius: Tokens.Radius.m).strokeBorder(.white.opacity(0.9), lineWidth: 1.5) }
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text(count, format: .number)
                            .textRole(.number)
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(count)))
                            .padding(.horizontal, Tokens.Spacing.xs)
                            .glassEffect(.regular, in: .capsule)
                            .offset(x: Tokens.Spacing.s, y: -Tokens.Spacing.s)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.impact(weight: .light), trigger: count)
        .accessibilityLabel(title)
        .accessibilityValue(Text(count, format: .number))
    }
}

private extension View {
    /// VoiceOver's two-finger double tap takes the picture, as it does in Camera. iOS only.
    @ViewBuilder func magicTapToShoot(_ action: @escaping () -> Void) -> some View {
        #if os(iOS)
        accessibilityAction(.magicTap, action)
        #else
        self
        #endif
    }
}

// MARK: - Short forms

public extension ButtonStyle where Self == ShutterButtonStyle {
    /// The shutter for a photo: `.buttonStyle(.shutter)`.
    static var shutter: ShutterButtonStyle { ShutterButtonStyle() }

    /// The shutter with a progress ring, or busy.
    static func shutter(progress: Double? = nil, isBusy: Bool = false) -> ShutterButtonStyle {
        ShutterButtonStyle(progress: progress, isBusy: isBusy)
    }
}

public extension PrimitiveButtonStyle where Self == HoldShutterButtonStyle {
    /// The shutter for a series: a tap takes one, holding takes a series and reports it in `onHold`.
    static func holdShutter(isRunning: Bool, progress: Double? = nil, isBusy: Bool = false,
                            onHold: @escaping (Bool) -> Void) -> HoldShutterButtonStyle {
        HoldShutterButtonStyle(isRunning: isRunning, progress: progress, isBusy: isBusy, onHold: onHold)
    }
}

public extension DisclosureGroupStyle where Self == CaptureDisclosureGroupStyle {
    /// Camera's top chevron and the row it opens: `.disclosureGroupStyle(.capture)`.
    static var capture: CaptureDisclosureGroupStyle { CaptureDisclosureGroupStyle() }
}
