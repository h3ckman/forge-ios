// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The guide at the top of a page the first time it's used: a full-color tile, a title and a
/// line, up to three features, the action that gets the page going and a quieter one, stacked
/// full width (rules 23, 24 and 36), and a close X. It's content, so it's a solid card (rule
/// 33), and it scrolls with the page. Health's intro cards are the model.
///
/// Use it where a page is empty or new and one action fills it: the Printer tab with no
/// printer, Create the first time. A tip teaches one control (rule 27); a spotlight shows where
/// things are (rule 46). It's iOS's own `GroupBox` in `IntroCardGroupBoxStyle`, and its X is a
/// `Button(role: .close)`.
public struct IntroCard: View {
    private let title: Text
    private let message: Text?
    private let systemImage: String
    private let color: Color
    private let features: [WhatsNewSheet.Feature]
    private let primary: FlowAction?
    private let secondary: FlowAction?
    private let closeTitle: Text?
    private let onClose: (() -> Void)?

    /// - Parameters:
    ///   - features: up to three rows; more are left out, since the card has to stay short.
    ///   - closeTitle: the close X's accessibility label; with `onClose`, the card shows the X.
    public init(title: Text, message: Text? = nil, systemImage: String, color: Color,
                features: [WhatsNewSheet.Feature] = [], primary: FlowAction? = nil, secondary: FlowAction? = nil,
                closeTitle: Text? = nil, onClose: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.color = color
        self.features = Array(features.prefix(3))
        self.primary = primary
        self.secondary = secondary
        self.closeTitle = closeTitle
        self.onClose = onClose
    }

    public var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    title
                        .textRole(.title)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    if let message {
                        message
                            .textRole(.body)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !features.isEmpty {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                        ForEach(features) { FeatureRow(feature: $0, openTitle: nil, tileSize: .small) }
                    }
                }
                if primary != nil || secondary != nil {
                    VStack(spacing: Tokens.Spacing.s) {
                        if let primary {
                            Button(action: primary.action) { primary.label }
                                .actionButton(.primary, fillsWidth: true)
                        }
                        if let secondary {
                            Button(action: secondary.action) { secondary.label }
                                .actionButton(.secondary, fillsWidth: true)
                        }
                    }
                }
            }
        } label: {
            HStack(alignment: .top) {
                IconTile(systemImage: systemImage, color: color, size: .large)
                Spacer(minLength: 0)
                if let onClose {
                    Button(role: .close, action: onClose) {
                        Label { closeTitle ?? Text("Close", bundle: .module, comment: "Intro card: close button") }
                            icon: { Image(systemName: "xmark") }
                            .labelStyle(.iconOnly)
                            .font(.footnote.weight(.semibold))
                            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .padding(.top, -Tokens.Spacing.s)
                    .padding(.trailing, -Tokens.Spacing.s)
                }
            }
        }
        .groupBoxStyle(IntroCardGroupBoxStyle())
        .accessibilityElement(children: .contain)
    }
}

/// The intro card's box: iOS's `GroupBox`, with the label (the tile and the X) above the
/// content, on the grouped surface at the card radius. Content, so solid, not glass (rule 33).
struct IntroCardGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            configuration.label
            configuration.content
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

#Preview("Intro card") {
    ScrollView {
        IntroCard(title: Text(verbatim: "Add Your Printer"), message: Text(verbatim: "See its status and send prints."),
                  systemImage: "printer.fill", color: .orange,
                  features: [.init(id: "live", title: Text(verbatim: "Live status"), detail: Text(verbatim: "Temperatures and progress."),
                                   systemImage: "gauge.with.dots.needle.67percent", color: .green)],
                  primary: FlowAction(Text(verbatim: "Set Up a Printer"), systemImage: "plus") {},
                  secondary: FlowAction(Text(verbatim: "Export G-code Instead")) {},
                  onClose: {})
            .padding()
    }
    .background(Backdrop.groupedBackground)
}
