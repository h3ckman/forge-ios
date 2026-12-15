// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Foundations › Motion's printed reveal: the mark and a word playing as a call site plays
/// them (`progress: nil`), at the Gallery's motion speed, with Play and the Reduce Motion
/// version. It draws its content only; put it in the page's card:
/// `card { PrintedRevealMotionSection(reduced: showsReduced, playAll: playAll) }`.
struct PrintedRevealMotionSection: View {
    /// Show the Reduce Motion version, as the page's switch asks.
    var reduced = false
    /// Plays again whenever it changes: the page's Play All.
    var playAll = 0

    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var plays = 0
    @ScaledMetric(relativeTo: .largeTitle) private var markSide = 120.0

    private var policy: MotionPolicy { MotionPolicy(speed: motion.speed, reduced: motion.reduced || reduced) }
    private var total: Double { PrintKnobs.mark.totalDuration() }

    private var detail: String {
        if policy.reduced { return String(localized: "Shown finished: motion is reduced.") }
        let seconds = motion.duration(total).formatted(.number.precision(.fractionLength(1)))
        return String(localized: "\(seconds) s from the first bead to rest at this speed, the strike included.")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(verbatim: "Duration.printedReveal").font(.subheadline.monospaced())
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: Tokens.Spacing.m)
                Button("Play", systemImage: "play.fill") { plays += 1 }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                    .accessibilityIdentifier("foundations.motion.printedReveal.play")
            }

            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.l))
                                                      : AnyLayout(HStackLayout(spacing: Tokens.Spacing.xl))
            layout {
                PrintedMark(.mark, progress: isSnapshot ? 1 : nil)
                    .frame(width: markSide, height: markSide)
                Text(verbatim: "Thingforge")
                    .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    .foregroundStyle(.tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .printedReveal(.text, progress: isSnapshot ? 1 : nil)
            }
            .frame(maxWidth: .infinity)
            .id("\(plays)-\(playAll)-\(policy.reduced)")
            .environment(\.forgeMotion, policy)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("The Thingforge mark and wordmark, printed in"))
            .accessibilityIdentifier("foundations.motion.printedReveal")

            Text("Prints at a constant speed, as a printer moves, and lands exactly on the artwork. Our animations' speed and Reduced come from Tune; Reduce Motion always wins. Every knob is on the Printed Reveal pattern's page.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
