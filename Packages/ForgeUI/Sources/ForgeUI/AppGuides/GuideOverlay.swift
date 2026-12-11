// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

// The app-guides overlay (forge D-49, `design/components/app-guides-overlay.md`): a scrim
// with a spotlight on a live control and a callout beside it. A screen marks the control
// with `.guideSpotlight(tipID)` and hosts the overlay at its root with
// `.guideSpotlightHost(paused:)`. The tip's rule, Show tips and TipKit's once-only decide
// whether it shows, as for any tip; the overlay shows one at a time, at most one per visit.

public extension View {
    /// Marks this control as the target of a spotlighted tip. Using the control ends the tip.
    func guideSpotlight(_ tipID: String) -> some View {
        modifier(GuideSpotlightTarget(tipID: tipID))
    }

    /// Shows spotlighted tips over this container. `paused` holds them back while the
    /// screen is busy (capturing, measuring, typing).
    func guideSpotlightHost(paused: Bool = false) -> some View {
        modifier(GuideSpotlightHost(paused: paused))
    }
}

struct GuideAnchorKey: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

private struct GuideSpotlightTarget: ViewModifier {
    let tipID: String
    @Environment(\.appGuides) private var guides

    func body(content: Content) -> some View {
        content
            .anchorPreference(key: GuideAnchorKey.self, value: .bounds) { [tipID: $0] }
            .simultaneousGesture(TapGesture().onEnded {
                guides?.tip(tipID)?.invalidate(reason: .actionPerformed)
                guides?.spotlightEnded(tipID)
            })
    }
}

private struct GuideSpotlightHost: ViewModifier {
    let paused: Bool
    @Environment(\.appGuides) private var guides
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownThisVisit: String?
    @State private var presented: GuidePresentation?

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(GuideAnchorKey.self) { anchors in
                GeometryReader { proxy in
                    if let found = current(anchors) {
                        GuideSpotlightOverlay(tip: found.tip, target: proxy[found.anchor], container: proxy.size,
                                              reduceMotion: reduceMotion,
                                              onAction: { act(on: found.tip, $0) }, onClose: { close(found.tip) })
                            .id(found.tip.id)
                            .onAppear { shownThisVisit = found.tip.id }
                    }
                }
            }
            .guidePresentation($presented)
            .onDisappear { shownThisVisit = nil }
    }

    /// The tip to show now: none while paused or once one has shown this visit (unless it's
    /// still up); otherwise the first marked tip TipKit would display.
    private func current(_ anchors: [String: Anchor<CGRect>]) -> (tip: GuideTip, anchor: Anchor<CGRect>)? {
        guard !paused, let guides, guides.showsTips else { return nil }
        let eligible = guides.eligibleTips
        for id in anchors.keys.sorted() where eligible.contains(id) && !guides.endedSpotlights.contains(id) {
            if let shown = shownThisVisit, shown != id { continue }
            if let tip = guides.tip(id), tip.shouldDisplay, let anchor = anchors[id] { return (tip: tip, anchor: anchor) }
        }
        return nil
    }

    private func close(_ tip: GuideTip) {
        tip.invalidate(reason: .tipClosed)
        guides?.spotlightEnded(tip.id)
    }

    private func act(on tip: GuideTip, _ actionID: String) {
        guard let guides else { return }
        presented = GuidePresentation.for(actionID, in: tip, guides: guides)
        guides.spotlightEnded(tip.id)
    }
}

/// The scrim with its feathered opening and accent ring, and the callout.
struct GuideSpotlightOverlay: View {
    let tip: GuideTip
    let target: CGRect
    let container: CGSize
    let reduceMotion: Bool
    let onAction: (String) -> Void
    let onClose: () -> Void
    @State private var arrived = false
    @State private var ringScale = 1.0
    @AccessibilityFocusState private var calloutFocused: Bool

    private var hole: CGRect { target.insetBy(dx: -Tokens.Spacing.s, dy: -Tokens.Spacing.s) }
    private var radius: CGFloat { min(Tokens.Radius.l, hole.height / 2) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            scrim
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(Color(Tokens.Color.accent), lineWidth: 2)
                .frame(width: hole.width, height: hole.height)
                .scaleEffect(ringScale)
                .position(x: hole.midX, y: hole.midY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            callout
        }
        .opacity(arrived ? 1 : 0)
        .sensoryFeedback(.selection, trigger: arrived) { _, new in new }
        .onAppear {
            withAnimation(.easeOut(duration: 0.25)) { arrived = true }
            calloutFocused = true
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.6).delay(0.25)) { ringScale = 1.08 }
            withAnimation(.easeInOut(duration: 0.6).delay(0.85)) { ringScale = 1 }
        }
    }

    /// Dims everything but the opening, which stays live: touches there reach the control.
    private var scrim: some View {
        Rectangle()
            .fill(Tokens.Color.scrim)
            .mask {
                Rectangle()
                    .overlay {
                        RoundedRectangle(cornerRadius: radius)
                            .frame(width: hole.width, height: hole.height)
                            .position(x: hole.midX, y: hole.midY)
                            .blur(radius: 6)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .contentShape(ScrimShape(hole: hole, radius: radius), eoFill: true)
            .onTapGesture(perform: onClose)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    // MARK: Callout

    private var width: CGFloat { min(container.width - 2 * Tokens.Spacing.l, 360) }

    /// Beside the target on the side with the most room: below or above it, or (when the
    /// window is short and wide) to its side.
    private var placement: Edge {
        let below = container.height - hole.maxY, above = hole.minY
        let leading = hole.minX, trailing = container.width - hole.maxX
        if WorkspaceLayout.isCompactHeight(container.height), max(leading, trailing) >= width + Tokens.Spacing.l {
            return trailing >= leading ? .trailing : .leading
        }
        return below >= above ? .bottom : .top
    }

    private var callout: some View {
        let edge = placement
        let gap = Tokens.Spacing.m
        return calloutCard
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
            .alignmentGuide(.leading) { d in
                switch edge {
                case .trailing: -(hole.maxX + gap)
                case .leading: -(hole.minX - gap - d.width)
                default: -min(max(Tokens.Spacing.l, hole.midX - d.width / 2), container.width - Tokens.Spacing.l - d.width)
                }
            }
            .alignmentGuide(.top) { d in
                switch edge {
                case .bottom: -(hole.maxY + gap)
                case .top: -(hole.minY - gap - d.height)
                default: -min(max(Tokens.Spacing.l, hole.midY - d.height / 2), container.height - Tokens.Spacing.l - d.height)
                }
            }
            .scaleEffect(arrived || reduceMotion ? 1 : 0.96)
            .offset(y: arrived || reduceMotion ? 0 : (edge == .top ? -8 : 8))
    }

    private var calloutCard: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                tip.title.font(.forge(Tokens.Typography.headline))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Tokens.Spacing.s)
                Button(String(localized: "Close", bundle: .module, comment: "App guides overlay: close the tip"),
                       systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Tokens.Color.Text.secondary)
                    .keyboardShortcut(.cancelAction)
            }
            if let message = tip.message {
                message.font(.forge(Tokens.Typography.body)).foregroundStyle(Tokens.Color.Text.secondary)
            }
            if !tip.entry.actions.isEmpty {
                HStack(spacing: Tokens.Spacing.s) {
                    ForEach(tip.entry.actions.prefix(2)) { action in
                        Button(action.title.resolved()) { onAction(action.id) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(Tokens.Spacing.l)
        .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.l))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityFocused($calloutFocused)
        .accessibilityAction(.escape, onClose)
    }
}

/// The whole container with the opening cut out, so only the scrim takes taps.
private struct ScrimShape: Shape {
    let hole: CGRect
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -2000, dy: -2000))
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius))
        return path
    }
}
