// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The Gallery's own control over a scene running full screen: a small glass circle in a
/// corner that opens Apple's `Menu`, with the scene's name, Tune, Move to and Close. The menu is
/// the system's; what's ours is the corner it sits in, the drag between corners and the fade
/// while the scene is used. `RunnerControlHost` puts it over the scene.
struct RunnerControl: View {
    let name: LocalizedStringResource
    let close: () -> Void
    let tune: () -> Void
    /// Tune differs from the device: the circle's symbol and Tune's fill.
    var tuneDiffers = false
    /// While Tune is open, the control stays shown.
    var tuneIsOpen = false
    /// Where the circle is, in the window's space: the only place the host takes touches.
    var placed: (CGRect) -> Void = { _ in }
    /// For previews and snapshots: the corner, the faded state, and assistive technology as on.
    var pinnedCorner: RunnerCorner?
    var startsFaded = false
    var assistiveTechnology: Bool?

    @AppStorage("runner.corner") private var savedCorner = RunnerCorner.standard
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.layoutDirection) private var layoutDirection
    @AccessibilityFocusState private var focused: Bool
    @State private var faded: Bool?
    @State private var touches = 0
    @State private var drag: CGSize = .zero
    @State private var area: CGSize = .zero

    private nonisolated static let space = "runner"
    /// Tests use the default corner, whatever was saved.
    private static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    private var corner: RunnerCorner { pinnedCorner ?? (Self.isTesting ? .standard : savedCorner) }
    /// VoiceOver and Switch Control keep it shown. Full Keyboard Access has no flag, so the faded
    /// control stays a live, focusable target rather than disappearing.
    private var assisted: Bool { assistiveTechnology ?? (voiceOver || switchControl) }
    private var isFaded: Bool { (faded ?? startsFaded) && !tuneIsOpen && !assisted }
    private var tuneSymbol: String { tuneDiffers ? EnvironmentSheet.systemImage : "wrench.adjustable" }

    var body: some View {
        circle
            // Measured before the drag's offset: mid-drag the pan already owns the touch.
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { placed($0) }
            .opacity(opacity)
            .offset(drag)
            .padding(insets)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner.alignment)
            .coordinateSpace(.named(Self.space))
            .onGeometryChange(for: CGSize.self) { $0.size } action: { area = $0 }
            .onChange(of: tuneIsOpen) { wake() }
            .task(id: touches) {
                guard !isSnapshot else { return }
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, !tuneIsOpen else { return }
                withAnimation(motion.resolve(.easeOut(duration: Tokens.Motion.Duration.standard))) { faded = true }
            }
            .task {
                // The way out is announced first, after the scene's cover has settled.
                try? await Task.sleep(for: .seconds(Tokens.Motion.Duration.slow))
                focused = true
            }
            // This host is apart from the scene's, so Esc needs its own way out here.
            .accessibilityAction(.escape, close)
    }

    private var circle: some View {
        Menu {
            Section {
                Button(action: tune) {
                    Label { Text(EnvironmentSheet.title) } icon: { Image(systemName: tuneSymbol) }
                }
                .accessibilityIdentifier("scene.tune")
                Menu {
                    ForEach(RunnerCorner.allCases.filter { $0 != corner }) { target in
                        Button { move(to: target) } label: {
                            Label { Text(target.place(in: layoutDirection).title) }
                                icon: { Image(systemName: target.place(in: layoutDirection).symbol) }
                        }
                    }
                } label: {
                    Label("Move to", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                }
            } header: {
                Text(name)
            }
            Divider()
            Button(action: close) {
                Label("Close Scene", systemImage: "xmark")
            }
            .accessibilityIdentifier("scene.close")
        } label: {
            CircleLabel(symbol: tuneDiffers ? "theatermasks.fill" : "theatermasks")
                // Grows no further than the first accessibility size, so at the largest sizes it
                // never covers the scene's title and takes its touches. The menu, which the system
                // sizes in full, carries the scene's name as its header; a Large Content Viewer
                // would need a long press, which is the menu's own.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .gesture(RunnerDrag(space: .named(Self.space), touched: wake, moved: { drag = $0 }, released: release))
        .accessibilityLabel(Text("Gallery Controls, \(Text(name))"))
        .accessibilityHint(Text("Shows Tune, Move to and Close."))
        .accessibilityAction(named: Text("Close Scene"), close)
        .accessibilityAction(named: Text(EnvironmentSheet.title), tune)
        // VoiceOver moves it without opening the menu.
        .accessibilityActions {
            ForEach(RunnerCorner.allCases.filter { $0 != corner }) { target in
                Button(String(localized: target.place(in: layoutDirection).moveTitle)) { move(to: target) }
            }
        }
        .accessibilityFocused($focused)
        .accessibilityIdentifier("scene.controls")
    }

    /// Nearly invisible while the scene is used; never below a legible level with Reduce
    /// Transparency or Increase Contrast, and never gone, so it stays a target.
    private var opacity: Double {
        guard isFaded else { return 1 }
        return reduceTransparency || contrast == .increased ? 0.6 : 0.25
    }

    /// Clear of the rows of buttons in the scene's bars: the navigation bar's at the top (on
    /// iPad, the tab bar shares it); at the bottom, the tab bar's bottom accessory, and on iPhone
    /// the tab bar under it. It may float over a large title or a search field, since the host
    /// takes its touches before the scene does.
    private var insets: EdgeInsets {
        let edge = Tokens.Spacing.l
        let row = Tokens.Size.hitTarget + Tokens.Spacing.l
        let top = row
        let bottom = sizeClass == .regular ? row + edge : row * 2
        return EdgeInsets(top: corner.isTop ? top : 0, leading: corner.isLeading ? edge : 0,
                          bottom: corner.isTop ? 0 : bottom, trailing: corner.isLeading ? 0 : edge)
    }

    /// A fling lands in the corner it's heading for: its end is projected as a scroll view
    /// decelerates, then the nearest corner takes it.
    private func release(at point: CGPoint, velocity: CGPoint) {
        let rate = UIScrollView.DecelerationRate.normal.rawValue
        let reach = rate / (1 - rate) / 1000
        let end = CGPoint(x: point.x + velocity.x * reach, y: point.y + velocity.y * reach)
        move(to: RunnerCorner(isTop: end.y < area.height / 2,
                              isLeading: (end.x < area.width / 2) == (layoutDirection == .leftToRight)))
    }

    private func move(to target: RunnerCorner) {
        wake()
        withAnimation(motion.resolveMovement(.forge())) {
            drag = .zero
            savedCorner = target
        }
        AccessibilityNotification.Announcement(String(localized: target.place(in: layoutDirection).announcement)).post()
    }

    private func wake() {
        touches += 1
        if faded ?? startsFaded {
            withAnimation(motion.resolve(.easeOut(duration: Tokens.Motion.Duration.quick))) { faded = false }
        }
    }
}

/// The circle's symbol, sized with the text it sits beside.
private struct CircleLabel: View {
    let symbol: String
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.hitTarget

    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .frame(minWidth: side - Tokens.Spacing.l, minHeight: side - Tokens.Spacing.l)
    }
}

/// The drag between corners: UIKit's pan on the circle, which waits for the menu's press, so a
/// tap or a press opens the menu and a touch that moves at once moves the control. Every touch on
/// the circle wakes the control, whatever it turns into.
private struct RunnerDrag: UIGestureRecognizerRepresentable {
    let space: NamedCoordinateSpace
    let touched: () -> Void
    let moved: (CGSize) -> Void
    let released: (CGPoint, CGPoint) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.touched = touched
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let translation = context.converter.translation(in: space) ?? .zero
        switch recognizer.state {
        case .began, .changed:
            moved(CGSize(width: translation.x, height: translation.y))
        case .ended:
            released(context.converter.location(in: space), context.converter.velocity(in: space) ?? .zero)
        case .cancelled:
            moved(.zero)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var touched: () -> Void = {}

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            touched()
            return true
        }

        /// The menu's own press comes first: touch-down opens it, and a slide then chooses an item.
        /// The pan starts only when the touch moves before the menu has claimed it. Only the
        /// control's own recognizers hold it back, never one on the window or the scene.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let own = gestureRecognizer.view, let other = otherGestureRecognizer.view else { return false }
            return other.isDescendant(of: own)
        }
    }
}

/// The four corners the control rests in, saved by name. Leading and trailing swap with the
/// layout direction; people see them as left and right (`place(in:)`).
enum RunnerCorner: String, CaseIterable, Identifiable {
    case topLeading, topTrailing, bottomLeading, bottomTrailing
    var id: String { rawValue }

    /// Below the navigation bar's own buttons on the trailing side, the side of a sheet's close
    /// X, clear of the back button and a large title's start.
    static let standard = RunnerCorner.topTrailing

    init(isTop: Bool, isLeading: Bool) {
        self = isTop ? (isLeading ? .topLeading : .topTrailing) : (isLeading ? .bottomLeading : .bottomTrailing)
    }

    var isTop: Bool { self == .topLeading || self == .topTrailing }
    var isLeading: Bool { self == .topLeading || self == .bottomLeading }
    var alignment: Alignment { Alignment(horizontal: isLeading ? .leading : .trailing, vertical: isTop ? .top : .bottom) }

    func place(in direction: LayoutDirection) -> RunnerPlace {
        let isLeft = isLeading == (direction == .leftToRight)
        return isTop ? (isLeft ? .topLeft : .topRight) : (isLeft ? .bottomLeft : .bottomRight)
    }
}

/// A corner as people see it on screen.
enum RunnerPlace: String {
    case topLeft = "topleft", topRight = "topright", bottomLeft = "bottomleft", bottomRight = "bottomright"

    var title: LocalizedStringResource {
        switch self {
        case .topLeft: "Top Left"
        case .topRight: "Top Right"
        case .bottomLeft: "Bottom Left"
        case .bottomRight: "Bottom Right"
        }
    }

    var moveTitle: LocalizedStringResource { "Move to \(title)" }
    var announcement: LocalizedStringResource { "Gallery Controls moved to \(title)" }
    var symbol: String { "rectangle.inset.\(rawValue).filled" }
}

#Preview("Top right") {
    ZStack {
        LinearGradient(colors: [.orange, .purple], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        RunnerControl(name: "Library", close: {}, tune: {})
    }
}

#Preview("Bottom left, Tune changed") {
    ZStack {
        LinearGradient(colors: [.orange, .purple], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        RunnerControl(name: "Library", close: {}, tune: {}, tuneDiffers: true, pinnedCorner: .bottomLeading)
    }
}
