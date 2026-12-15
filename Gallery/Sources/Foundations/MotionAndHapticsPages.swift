// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FoundationsView {
    /// Each motion token, played on a track, beside its Reduce Motion version; and the
    /// system's springs, which we use first (rule 38). Everything plays at the Gallery's motion speed.
    struct MotionPage: View {
        @Environment(\.forgeMotion) private var motion
        @State private var showsReduced = false
        @State private var playAll = 0

        private static let durations: [(String, Double, LocalizedStringResource)] = [
            ("quick", Tokens.Motion.Duration.quick, "Small changes: a chip, a check, a fade."),
            ("standard", Tokens.Motion.Duration.standard, "Most of the kit's own motion."),
            ("slow", Tokens.Motion.Duration.slow, "Bigger moves: rows arriving, the stage's Replay."),
            ("holdToConfirm", Tokens.Motion.Duration.holdToConfirm, "How long a hold-to-confirm button fills."),
        ]
        private static let easings: [(String, CubicBezier, LocalizedStringResource)] = [
            ("standard", Tokens.Motion.Easing.standard, "Moving within the screen."),
            ("decelerate", Tokens.Motion.Easing.decelerate, "Arriving on screen."),
            ("accelerate", Tokens.Motion.Easing.accelerate, "Leaving the screen."),
        ]
        private static let springs: [(String, Animation)] = [(".smooth", .smooth), (".snappy", .snappy), (".bouncy", .bouncy)]

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                        Label {
                            Text("Motion: \(Text(motion.name))")
                        } icon: {
                            Image(systemName: "gauge.with.dots.needle.50percent")
                        }
                        .font(.headline)
                        Toggle("Show the Reduce Motion versions", isOn: $showsReduced)
                            .accessibilityIdentifier("foundations.motion.reduced")
                        Text("With Reduce Motion, a move becomes a fade or nothing, and nothing essential is shown only through motion (rule 39).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(Tokens.Spacing.l)
                    .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))

                    Block(Text("Durations"), note: Text("Tokens.Motion.Duration, with the standard easing.")) {
                        card {
                            ForEach(Self.durations, id: \.0) { name, duration, use in
                                MotionRow(title: "Duration.\(name)", value: "\(duration.formatted()) s", use: use,
                                          animation: .forge(duration: duration), reduced: showsReduced, playAll: playAll)
                            }
                        }
                    }
                    Block(Text("Easings"), note: Text("Tokens.Motion.Easing, each at the slow duration so the curve shows.")) {
                        card {
                            ForEach(Self.easings, id: \.0) { name, easing, use in
                                MotionRow(title: "Easing.\(name)", value: nil, use: use, easing: easing,
                                          animation: .forge(duration: Tokens.Motion.Duration.slow, easing: easing),
                                          reduced: showsReduced, playAll: playAll)
                            }
                        }
                    }
                    Block(Text("System springs"), note: Text("iOS's own motion comes first; a spring for anything that follows a finger or settles.")) {
                        card {
                            ForEach(Self.springs, id: \.0) { name, spring in
                                MotionRow(title: name, value: nil, use: "Animation\(name)", animation: spring,
                                          reduced: showsReduced, playAll: playAll)
                            }
                        }
                    }
                    Block(Text("The printed icon"), note: Text("Thingforge's icon drawn as if it were being printed, layer by layer, with sliders for its settings. It's being designed in the printed-icon study (h3ckman/forge#144) and arrives here in Phase 0b.")) {
                        card {
                            HStack(spacing: Tokens.Spacing.m) {
                                Image(systemName: "square.3.layers.3d.down.right")
                                    .font(.title)
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                                Text("Coming in Phase 0b: the reveal, its speed and layer controls, and its Reduce Motion version.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("foundations.motion.printedIcon")
                        }
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .pageControls("Motion") {
                Toggle("Show the Reduce Motion versions", isOn: $showsReduced)
                Button("Play All", systemImage: "play.fill") { playAll += 1 }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Play All", systemImage: "play.fill") { playAll += 1 }
                        .accessibilityIdentifier("foundations.motion.play-all")
                }
            }
        }

        private func card(@ViewBuilder _ content: () -> some View) -> some View {
            VStack(spacing: Tokens.Spacing.l) { content() }
                .padding(Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
    }

    /// Every haptic Thingforge uses, a button each.
    struct HapticsPage: View {
        var body: some View {
            List {
                Section {
                    HapticRow(name: "Selection", code: ".selection", use: "Choosing a chip, a tab or a picker value",
                              systemImage: "hand.point.up.left", feedback: .selection)
                    HapticRow(name: "Success", code: ".success", use: "Copied, saved, a print finished",
                              systemImage: "checkmark.circle", feedback: .success)
                    HapticRow(name: "Warning", code: ".warning", use: "A slice with warnings, a filament running low",
                              systemImage: "exclamationmark.triangle", feedback: .warning)
                    HapticRow(name: "Error", code: ".error", use: "A print or a connection failed",
                              systemImage: "xmark.octagon", feedback: .error)
                } header: {
                    Text("Results")
                }
                Section {
                    HapticRow(name: "Heavy impact", code: ".impact(weight: .heavy)", use: "A hold-to-confirm button acting",
                              systemImage: "hand.raised", feedback: .impact(weight: .heavy))
                    HapticRow(name: "Light impact", code: ".impact(weight: .light)", use: "Pressing an action button",
                              systemImage: "hand.tap", feedback: .impact(weight: .light))
                    HapticRow(name: "Increase", code: ".increase", use: "Stepping a number up", systemImage: "plus.circle",
                              feedback: .increase)
                    HapticRow(name: "Decrease", code: ".decrease", use: "Stepping a number down", systemImage: "minus.circle",
                              feedback: .decrease)
                    HapticRow(name: "Alignment", code: ".alignment", use: "A part snapping on the plate",
                              systemImage: "align.horizontal.center", feedback: .alignment)
                    HapticRow(name: "Start", code: ".start", use: "A print starting", systemImage: "play.circle", feedback: .start)
                    HapticRow(name: "Stop", code: ".stop", use: "A print stopping", systemImage: "stop.circle", feedback: .stop)
                } header: {
                    Text("Actions")
                } footer: {
                    Text("Haptics play on an iPhone; the simulator and most iPads play none. Each comes from sensoryFeedback, so it follows the system's System Haptics setting.")
                }
            }
        }
    }
}

/// A motion token on a track: Play moves the print head across, or, in its Reduce Motion
/// version, fades it from one end to the other.
private struct MotionRow: View {
    let title: String
    let value: String?
    let use: LocalizedStringResource
    var easing: CubicBezier?
    let animation: Animation
    let reduced: Bool
    let playAll: Int
    @State private var moved = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: title).font(.callout.monospaced().weight(.semibold))
                if let value { Text(verbatim: value).font(.callout).monospacedDigit().foregroundStyle(.secondary) }
                Spacer()
                Button("Play", systemImage: moved ? "backward.fill" : "play.fill") { moved.toggle() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .accessibilityIdentifier("foundations.motion.\(title)")
            }
            HStack(spacing: Tokens.Spacing.m) {
                if let easing {
                    FoundationsView.EasingCurve(easing: easing)
                        .stroke(Tokens.Color.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget * 0.75)
                        .accessibilityHidden(true)
                }
                track
            }
            Text(use).font(.footnote).foregroundStyle(.secondary)
        }
        .onChange(of: playAll) { moved.toggle() }
    }

    private var head: some View {
        Image(systemName: "printer.fill")
            .font(.footnote)
            .foregroundStyle(Tokens.Color.onAccent)
            .padding(Tokens.Spacing.xs)
            .background(Tokens.Color.accent, in: .circle)
            .padding(Tokens.Spacing.xxs)
    }

    @ViewBuilder private var track: some View {
        let bar = Capsule().fill(Tokens.Color.surfaceSecondary).frame(height: Tokens.Spacing.xxl)
        if reduced {
            bar
                .overlay(alignment: .leading) { head.opacity(moved ? 0 : 1) }
                .overlay(alignment: .trailing) { head.opacity(moved ? 1 : 0) }
                .animation(.forge(duration: Tokens.Motion.Duration.quick), value: moved)
        } else {
            bar
                .overlay(alignment: moved ? .trailing : .leading) { head }
                .paced(animation, value: moved)
        }
    }
}

/// A haptic and where we use it; tapping plays it.
private struct HapticRow: View {
    let name: LocalizedStringResource
    let code: String
    let use: LocalizedStringResource
    let systemImage: String
    let feedback: SensoryFeedback
    @State private var plays = 0

    var body: some View {
        Button { plays += 1 } label: {
            HStack(spacing: Tokens.Spacing.m) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .symbolEffect(.bounce, value: plays)
                    .frame(minWidth: Tokens.Size.hitTarget * 0.75)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(name).foregroundStyle(.primary)
                    Text(verbatim: code).font(.caption.monospaced()).foregroundStyle(.secondary)
                    Text(use).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "play.circle").foregroundStyle(.tint).accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(feedback, trigger: plays)
        .accessibilityIdentifier("foundations.haptics.\(code)")
    }
}
