// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// One stop of a spotlight: the target it lights (the id given to `spotlightTarget(_:)`), and
/// a short explanation shown beside it.
public struct SpotlightStep: Identifiable {
    public let id: String
    public let title: Text
    public let message: Text?
    public let systemImage: String?
    /// The corner radius of the target itself. The hole's corners are this plus the padding
    /// around the target, so the hole is concentric with it (`docs/conventions/ui.md` rule 13); nil
    /// treats the target as a capsule.
    public let targetCornerRadius: CGFloat?

    public init(target id: String, title: Text, message: Text? = nil, systemImage: String? = nil,
                targetCornerRadius: CGFloat? = nil) {
        self.id = id
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.targetCornerRadius = targetCornerRadius
    }
}

/// How a spotlight ended: Done on the last step, or dismissed early (Escape, a tap outside the
/// hole, VoiceOver's escape gesture), or faded on its own.
public enum SpotlightEnding: Sendable, Equatable {
    case finished, dismissed, faded
}

public extension View {
    /// Marks this view as a place a spotlight can light, under `id`. Its frame reaches the
    /// spotlight through an anchor preference; the view itself stays as it is, focusable and
    /// tappable through the hole.
    func spotlightTarget(_ id: String) -> some View {
        // Transform, not set, so targets nested inside another target keep their own frames.
        transformAnchorPreference(key: SpotlightAnchors.self, value: .bounds) { $0[id] = $1 }
    }

    /// Dims this view under a tinted scrim and cuts a concentric hole around each step's
    /// target in turn, with the step's explanation beside it (`docs/conventions/ui.md` rule 46).
    /// iOS has no coach marks: a TipKit popover tip teaches one control, a spotlight shows
    /// where things are on a screen that's new.
    ///
    /// - A tour shows Next on every step but the last, and Done on the last; Return is Next
    ///   and Escape ends it.
    /// - With `fadesAfter`, it shows the first step without buttons, for a feature that just
    ///   arrived, and fades on its own after that many seconds of reading time. It stays while
    ///   VoiceOver is on, with Done, so it's never gone before it's read.
    /// - A tap outside the hole dismisses it; the target under the hole keeps working.
    /// - VoiceOver moves to each step's explanation as it appears ("1 of 3"); the target stays
    ///   reachable, and the escape gesture dismisses.
    /// - It moves between targets with the kit's motion (`\.forgeMotion`), and appears and
    ///   leaves as a fade, or at once when motion is reduced (rule 39).
    ///
    /// Apply it to the screen (or the region) the targets are in, so the scrim covers it.
    func spotlight(_ steps: [SpotlightStep], isPresented: Binding<Bool>, nextTitle: Text, doneTitle: Text,
                   scrim: Color = Color(Tokens.Color.scrim), fadesAfter seconds: Double? = nil,
                   onEnd: @escaping (SpotlightEnding) -> Void = { _ in }) -> some View {
        modifier(SpotlightModifier(steps: steps, isPresented: isPresented, nextTitle: nextTitle, doneTitle: doneTitle,
                                   scrim: scrim, fadesAfter: seconds, onEnd: onEnd))
    }
}

/// The frames of every `spotlightTarget` inside a spotlight, by id.
struct SpotlightAnchors: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private struct SpotlightModifier: ViewModifier {
    let steps: [SpotlightStep]
    @Binding var isPresented: Bool
    let nextTitle: Text
    let doneTitle: Text
    let scrim: Color
    let fadesAfter: Double?
    let onEnd: (SpotlightEnding) -> Void

    @State private var index = 0
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(SpotlightAnchors.self) { anchors in
                GeometryReader { proxy in
                    if isPresented, steps.indices.contains(index) {
                        SpotlightOverlay(step: steps[index], index: index, count: steps.count,
                                         hole: anchors[steps[index].id].map { proxy[$0] }, bounds: proxy.size,
                                         nextTitle: nextTitle, doneTitle: doneTitle, scrim: scrim, fadesAfter: fadesAfter,
                                         next: next, end: end)
                            .transition(.opacity)
                    }
                }
                .paced(.forge(duration: Tokens.Motion.Duration.standard), value: isPresented)
            }
            .onChange(of: isPresented) { _, presented in if presented { index = 0 } }
    }

    private func next() {
        if index + 1 < steps.count {
            withAnimation(motion.resolveMovement(.forge(duration: Tokens.Motion.Duration.slow))) { index += 1 }
        } else {
            end(.finished)
        }
    }

    private func end(_ ending: SpotlightEnding) {
        isPresented = false
        onEnd(ending)
    }
}

private struct SpotlightOverlay: View {
    let step: SpotlightStep
    let index: Int
    let count: Int
    /// The target's frame in the overlay's space; nil when it isn't on screen.
    let hole: CGRect?
    let bounds: CGSize
    let nextTitle: Text
    let doneTitle: Text
    let scrim: Color
    let fadesAfter: Double?
    let next: () -> Void
    let end: (SpotlightEnding) -> Void

    @AccessibilityFocusState private var calloutFocused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.forgeMotion) private var motion

    private var padding: CGFloat { Tokens.Spacing.s }

    /// The hole: the target grown by the padding, its corners grown by the same amount.
    private var cutout: (rect: CGRect, radius: CGFloat)? {
        guard let hole else { return nil }
        let rect = hole.insetBy(dx: -padding, dy: -padding)
        let inner = step.targetCornerRadius ?? min(hole.width, hole.height) / 2
        return (rect, min(inner + padding, min(rect.width, rect.height) / 2))
    }

    var body: some View {
        let shape = ScrimShape(hole: cutout?.rect ?? .zero, radius: cutout?.radius ?? 0)
        ZStack(alignment: .topLeading) {
            shape
                .fill(scrim, style: FillStyle(eoFill: true))
                .contentShape(shape, eoFill: true)
                .onTapGesture { end(.dismissed) }
                .accessibilityHidden(true)
            callout
        }
        .frame(width: bounds.width, height: bounds.height)
        .task(id: index) {
            calloutFocused = true
            guard let fadesAfter, !voiceOver else { return }
            try? await Task.sleep(for: .seconds(fadesAfter))
            if !Task.isCancelled { end(.faded) }
        }
    }

    private var tour: Bool { fadesAfter == nil }
    /// A stop that would fade shows Done instead while VoiceOver is on.
    private var showsButtons: Bool { tour || voiceOver }

    private var callout: some View {
        let width = min(bounds.width - Tokens.Spacing.l * 2, 360)
        let below = (cutout?.rect.midY ?? 0) < bounds.height / 2
        let leading = cutout.map { min(max($0.rect.midX - width / 2, Tokens.Spacing.l), bounds.width - width - Tokens.Spacing.l) }
            ?? (bounds.width - width) / 2
        return VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                if let symbol = step.systemImage {
                    Image(systemName: symbol).foregroundStyle(.tint)
                }
                step.title.font(.headline)
                    .accessibilityFocused($calloutFocused)
                Spacer(minLength: 0)
                if tour, count > 1 {
                    Text("\(index + 1) of \(count)", bundle: .module, comment: "Spotlight: which step of the tour this is")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            if let message = step.message {
                message.font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsButtons {
                HStack {
                    Spacer()
                    if index + 1 < count {
                        Button(action: next) { nextTitle }
                            .actionButton(.primary)
                            .keyboardShortcut(.defaultAction)
                    } else {
                        Button { end(.finished) } label: { doneTitle }
                            .actionButton(.primary)
                            .keyboardShortcut(.defaultAction)
                    }
                }
                // Escape ends the tour from any step.
                Button { end(.dismissed) } label: { EmptyView() }
                    .keyboardShortcut(.cancelAction)
                    .frame(width: 0, height: 0)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(width: width, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { end(.dismissed) }
        .accessibilitySortPriority(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: below ? .topLeading : .bottomLeading)
        .padding(.leading, leading)
        .padding(below ? .top : .bottom,
                 below ? (cutout?.rect.maxY ?? bounds.height / 3) + Tokens.Spacing.m
                       : bounds.height - (cutout?.rect.minY ?? bounds.height) + Tokens.Spacing.m)
        .id(index)
        .transition(.opacity)
    }
}

/// The scrim with its hole: the whole rectangle, then the hole, filled even-odd. Animatable,
/// so the hole slides and resizes from one target to the next.
private struct ScrimShape: Shape {
    var hole: CGRect
    var radius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat>> {
        get { AnimatablePair(AnimatablePair(hole.minX, hole.minY), AnimatablePair(AnimatablePair(hole.width, hole.height), radius)) }
        set {
            hole = CGRect(x: newValue.first.first, y: newValue.first.second,
                          width: newValue.second.first.first, height: newValue.second.first.second)
            radius = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if hole.width > 0, hole.height > 0 {
            path.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        }
        return path
    }
}

#Preview("Spotlight") {
    @Previewable @State var presented = true
    VStack(spacing: Tokens.Spacing.xl) {
        Button("Slice", systemImage: "square.stack.3d.up") {}
            .buttonStyle(.borderedProminent)
            .spotlightTarget("slice")
        Button("Print", systemImage: "printer") { presented = true }
            .buttonStyle(.bordered)
            .spotlightTarget("print")
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .spotlight([SpotlightStep(target: "slice", title: Text(verbatim: "Slice"), message: Text(verbatim: "Turns the plate into G-code.")),
                SpotlightStep(target: "print", title: Text(verbatim: "Print"), message: Text(verbatim: "Sends it to your printer."))],
               isPresented: $presented, nextTitle: Text(verbatim: "Next"), doneTitle: Text(verbatim: "Done"))
}
