// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// How a Siri card's stage shows it: once, in Light and Dark side by side, or at four text sizes
/// from the smallest to the largest accessibility size.
enum SiriLook: String, CaseIterable {
    case plain = "Plain", lightAndDark = "Light and Dark", textSizes = "Text Sizes"

    static let control = EntryControl.choice("look", "Look", allCases.map(\.rawValue))
    static let sizes: [(DynamicTypeSize, LocalizedStringResource)] = [
        (.xSmall, "Extra Small"), (.large, "Large (Default)"), (.xxxLarge, "Extra Extra Extra Large"),
        (.accessibility3, "Accessibility 3"),
    ]
}

/// The plain stage a Siri card is judged on: the card on a neutral solid surface at a snippet's
/// width, standing in for Siri's own platter, which is never drawn (the cards are content; Siri
/// brings the rest). The Look control repeats it in Light and Dark, or at every text size.
struct SiriStage<Card: View>: View {
    let context: EntryContext
    @ViewBuilder let card: () -> Card

    private var look: SiriLook { SiriLook(rawValue: context.choice("look")) ?? .plain }

    var body: some View {
        Group {
            switch look {
            case .plain:
                SiriPlate(card: card)
            case .lightAndDark:
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Tokens.Spacing.l) { pair }
                    VStack(spacing: Tokens.Spacing.l) { pair }
                }
            case .textSizes:
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    ForEach(SiriLook.sizes, id: \.0) { size, name in
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                            Text(name).font(.caption).foregroundStyle(.secondary)
                            SiriPlate(card: card).dynamicTypeSize(size)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(context.id("card"))
    }

    @ViewBuilder private var pair: some View {
        ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(scheme == .light ? "Light" : "Dark").font(.caption).foregroundStyle(.secondary)
                SiriPlate(card: card)
            }
            .padding(Tokens.Spacing.m)
            .background(.background, in: .rect(cornerRadius: Tokens.Radius.xl))
            .environment(\.colorScheme, scheme)
        }
    }
}

/// One card on its neutral surface.
private struct SiriPlate<Card: View>: View {
    @ViewBuilder let card: () -> Card

    var body: some View {
        card()
            .frame(maxWidth: 420)
            .background(.background.secondary, in: .rect(cornerRadius: Tokens.Radius.xl))
            .overlay { RoundedRectangle(cornerRadius: Tokens.Radius.xl).strokeBorder(.separator, lineWidth: 0.5) }
    }
}

/// Buttons under a card that answer for Siri, so a flow can go on in the Gallery. They're the
/// stage's, not the card's: Siri draws its own.
struct SiriAnswerBar: View {
    let context: EntryContext
    let confirm: String
    let isDestructive: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Text(context.text("Answer as you would to Siri:"))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button(context.text("Cancel"), role: .cancel, action: onCancel)
                    .actionButton(.secondary)
                Button(context.text(confirm), role: isDestructive ? .destructive : nil, action: onConfirm)
                    .actionButton(.primary)
                    .accessibilityIdentifier(context.id("confirm"))
            }
        }
    }
}

/// The sample camera still: our drawn feed, frozen.
struct SampleStill: View {
    var subject: PrintFeed.Subject = .vase
    var moment = PrintFeed.stillMoment

    var body: some View {
        PrintFeed(subject: subject, lighting: .warm, moment: moment, label: "CAM 1")
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            .accessibilityLabel(Text("Camera still of the print"))
    }
}
