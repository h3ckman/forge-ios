// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The Gallery's own control over a scene running full screen: a small glass circle in a
/// corner, nearly invisible while the scene is used, that opens into Tune, the scene's name and
/// Close. It drags to any corner and stays there for every scene. Only its own frame takes
/// touches while it's closed, and its corners sit clear of the scene's bars, tab bar and search.
struct RunnerControl: View {
    let name: LocalizedStringResource
    let close: () -> Void
    let tune: () -> Void
    /// Tune's symbol: filled once Tune differs from the device.
    var tuneSymbol = "wrench.adjustable"
    /// Counts taps on the scene, each of which brings the control back.
    var reveals = 0
    /// While Tune is open, the control stays shown.
    var tuneIsOpen = false
    /// For previews and snapshots: the state it starts in, and assistive technology as on.
    var startsExpanded = false
    var startsFaded = false
    var assistiveTechnology: Bool?

    @AppStorage("runner.corner") private var savedCorner = RunnerCorner.standard
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.layoutDirection) private var layoutDirection
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.hitTarget
    @AccessibilityFocusState private var focus: Focus?
    @State private var expanded: Bool?
    @State private var faded: Bool?
    @State private var touches = 0
    @State private var focusedOnce = false
    @State private var drag: CGSize = .zero
    /// When a drag last ended: the release that follows it isn't a tap. A time, not a flag, so a
    /// press the system cancels during the drag can't leave it set for the next tap.
    @State private var movedAt = Date.distantPast
    @State private var area: CGSize = .zero
    @Namespace private var glass

    private enum Focus: Hashable { case circle, panel }

    private static let space = "runner"
    /// Tests and snapshots use the default corner, whatever was saved.
    private static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    private var corner: RunnerCorner { isSnapshot || Self.isTesting ? .standard : savedCorner }
    private var isExpanded: Bool { expanded ?? startsExpanded }
    /// VoiceOver and Switch Control keep it shown. Full Keyboard Access has no flag, so the faded
    /// control stays a live, focusable target rather than disappearing.
    private var assisted: Bool { assistiveTechnology ?? (voiceOver || switchControl) }
    private var isFaded: Bool { (faded ?? startsFaded) && !isExpanded && !tuneIsOpen && !assisted }

    var body: some View {
        control
            .padding(insets)
            .offset(drag)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner.alignment)
            .coordinateSpace(.named(Self.space))
            .onGeometryChange(for: CGSize.self) { $0.size } action: { area = $0 }
            // A tap on the scene closes the panel, as a menu does, or brings the control back.
            .onChange(of: reveals) { if isExpanded { setExpanded(false) } else { wake() } }
            .onChange(of: tuneIsOpen) { wake() }
            .task(id: touches) {
                guard !isSnapshot else { return }
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, !isExpanded, !tuneIsOpen else { return }
                withAnimation(motion.resolve(.easeOut(duration: Tokens.Motion.Duration.standard))) { faded = true }
            }
            .task {
                // The way out is announced first, once, after the scene's cover has settled.
                guard !focusedOnce else { return }
                focusedOnce = true
                try? await Task.sleep(for: .seconds(Tokens.Motion.Duration.slow))
                focus = .circle
            }
    }

    private var control: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            if isExpanded {
                panel
            } else {
                circle
            }
        }
        .opacity(opacity)
        .accessibilitySortPriority(1)
    }

    private var circle: some View {
        Button {
            if Date.now.timeIntervalSince(movedAt) < Tokens.Motion.Duration.slow { return }
            // A tap on the faded circle brings it back and opens it at once; the panel grows
            // inward from the corner, so the tap never lands on Close.
            setExpanded(true)
        } label: {
            Image(systemName: "theatermasks")
                .font(.body.weight(.semibold))
                .frame(minWidth: side - Tokens.Spacing.l, minHeight: side - Tokens.Spacing.l)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .glassEffectID("control", in: glass)
        .glassEffectTransition(motion.reduced ? .materialize : .matchedGeometry)
        .simultaneousGesture(moving)
        .accessibilityLabel(label)
        .accessibilityValue(Text("Collapsed"))
        .accessibilityHint(Text("Shows Close and Tune."))
        .accessibilityAction(named: Text("Close Scene"), close)
        .accessibilityAction(named: Text(EnvironmentSheet.title), tune)
        .modifier(MoveActions(current: corner) { move(to: $0) })
        .accessibilityFocused($focus, equals: .circle)
        .accessibilityIdentifier("scene.controls")
    }

    /// Opens from the corner it sits in: its circle stays at the corner's side, and the panel
    /// grows inward from there.
    private var panel: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: corner.isLeading ? .leading : .trailing, spacing: Tokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
        return layout {
            if corner.isLeading { hideButton }
            Button(action: tune) {
                Label { Text(EnvironmentSheet.title) } icon: { Image(systemName: tuneSymbol) }
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
                    .frame(minHeight: side)
                    .contentShape(.rect)
            }
            .accessibilityFocused($focus, equals: .panel)
            .accessibilityIdentifier("scene.tune")
            Text(name)
                .textRole(.caption)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            Button(role: .close, action: close)
                .labelStyle(.iconOnly)
                .frame(minWidth: side, minHeight: side)
                .contentShape(.circle)
                .accessibilityLabel(Text("Close Scene"))
                .accessibilityIdentifier("scene.close")
            if !corner.isLeading { hideButton }
        }
        .buttonStyle(.borderless)
        // A row has the hide button at the corner's side; a column needs room on both.
        .padding(typeSize.isAccessibilitySize ? .horizontal : corner.isLeading ? .trailing : .leading, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.xxs)
        // The whole panel takes touches, so a tap between its buttons never reaches the scene.
        .contentShape(.rect(cornerRadius: side / 2 + Tokens.Spacing.xxs))
        .onTapGesture {}
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: side / 2 + Tokens.Spacing.xxs))
        .glassEffectID("control", in: glass)
        .glassEffectTransition(motion.reduced ? .materialize : .matchedGeometry)
        .accessibilityElement(children: .contain)
    }

    private var hideButton: some View {
        Button { setExpanded(false) } label: {
            symbol("theatermasks.fill")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(Text("Expanded"))
        .accessibilityHint(Text("Hides Close and Tune."))
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.body.weight(.semibold))
            .frame(width: side, height: side)
            .contentShape(.circle)
    }

    private var label: Text { Text("Gallery Controls, \(Text(name))") }

    /// Nearly invisible while the scene is used; never below a legible level with Reduce
    /// Transparency or Increase Contrast, and never gone, so it stays a target.
    private var opacity: Double {
        guard isFaded else { return 1 }
        return reduceTransparency || contrast == .increased ? 0.6 : 0.25
    }

    /// Clear of the scene's own chrome: below the navigation bar's buttons and a search field
    /// under them (on iPad, the tab bar shares the buttons' row), above the tab bar, its
    /// accessory and search at the bottom.
    private var insets: EdgeInsets {
        let edge = Tokens.Spacing.l
        // Below the bar's buttons and a search field under them: a scene's bars take the touches
        // in their region, even under a view drawn over them.
        let top = Tokens.Size.hitTarget * 3 + Tokens.Spacing.l
        let bottom = sizeClass == .regular ? Tokens.Size.hitTarget * 2 + Tokens.Spacing.l
                                           : Tokens.Size.hitTarget * 3 + Tokens.Spacing.l
        return EdgeInsets(top: corner.isTop ? top : 0, leading: corner.isLeading ? edge : 0,
                          bottom: corner.isTop ? 0 : bottom, trailing: corner.isLeading ? 0 : edge)
    }

    private var moving: some Gesture {
        DragGesture(minimumDistance: Tokens.Spacing.s, coordinateSpace: .named(Self.space))
            .onChanged { value in drag = value.translation }
            .onEnded { value in
                // A tap ends a drag too; only a real move takes the release from the button.
                guard hypot(value.translation.width, value.translation.height) >= Tokens.Spacing.s else {
                    drag = .zero
                    return
                }
                movedAt = .now
                let point = value.location
                move(to: RunnerCorner(isTop: point.y < area.height / 2,
                                      isLeading: (point.x < area.width / 2) == (layoutDirection == .leftToRight)))
            }
    }

    private func move(to target: RunnerCorner) {
        wake()
        withAnimation(motion.resolveMovement(.forge())) {
            drag = .zero
            savedCorner = target
        }
        AccessibilityNotification.Announcement(String(localized: target.announcement)).post()
    }

    private func setExpanded(_ value: Bool) {
        wake()
        withAnimation(motion.resolveMovement(.forge()) ?? motion.resolve(.forge())) { expanded = value }
        focus = value ? .panel : .circle
    }

    private func wake() {
        touches += 1
        if faded ?? startsFaded {
            withAnimation(motion.resolve(.easeOut(duration: Tokens.Motion.Duration.quick))) { faded = false }
        }
    }
}

/// The four corners the control rests in, saved by name.
enum RunnerCorner: String, CaseIterable, Identifiable {
    case topLeading, topTrailing, bottomLeading, bottomTrailing
    var id: String { rawValue }

    /// Below the navigation bar's own buttons on the trailing side, the side of a sheet's close
    /// X, clear of the back button and a large title's start.
    static let standard = RunnerCorner.topTrailing

    init(isTop: Bool, isLeading: Bool) {
        switch (isTop, isLeading) {
        case (true, true): self = .topLeading
        case (true, false): self = .topTrailing
        case (false, true): self = .bottomLeading
        case (false, false): self = .bottomTrailing
        }
    }

    var isTop: Bool { self == .topLeading || self == .topTrailing }
    var isLeading: Bool { self == .topLeading || self == .bottomLeading }

    var alignment: Alignment {
        switch self {
        case .topLeading: .topLeading
        case .topTrailing: .topTrailing
        case .bottomLeading: .bottomLeading
        case .bottomTrailing: .bottomTrailing
        }
    }

    var moveTitle: LocalizedStringResource {
        switch self {
        case .topLeading: "Move to Top Leading Corner"
        case .topTrailing: "Move to Top Trailing Corner"
        case .bottomLeading: "Move to Bottom Leading Corner"
        case .bottomTrailing: "Move to Bottom Trailing Corner"
        }
    }

    var announcement: LocalizedStringResource {
        switch self {
        case .topLeading: "Gallery Controls moved to the top leading corner"
        case .topTrailing: "Gallery Controls moved to the top trailing corner"
        case .bottomLeading: "Gallery Controls moved to the bottom leading corner"
        case .bottomTrailing: "Gallery Controls moved to the bottom trailing corner"
        }
    }
}

/// VoiceOver's way to move the control: one action per other corner.
private struct MoveActions: ViewModifier {
    let current: RunnerCorner
    let move: (RunnerCorner) -> Void

    func body(content: Content) -> some View {
        content.accessibilityActions {
            ForEach(RunnerCorner.allCases.filter { $0 != current }) { corner in
                Button(String(localized: corner.moveTitle)) { move(corner) }
            }
        }
    }
}

#Preview("Closed") {
    ZStack {
        LinearGradient(colors: [.orange, .purple], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        RunnerControl(name: "Library", close: {}, tune: {})
    }
}

#Preview("Open") {
    ZStack {
        LinearGradient(colors: [.orange, .purple], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        RunnerControl(name: "Library", close: {}, tune: {}, startsExpanded: true)
    }
}
