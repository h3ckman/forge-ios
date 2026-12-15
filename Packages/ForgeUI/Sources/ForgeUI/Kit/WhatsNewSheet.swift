// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What's New and the welcome: optional hero art, a large title, the features as icon-tile rows
/// with an optional Open button each, Learn More rows, a note, and Continue full width at the
/// bottom with an optional Not Now under it (`docs/ui-rules.md` rules 10, 23, 24, 26 and 36).
/// Present it in a sheet; Continue closes it. For a welcome in several steps, `WelcomePager`
/// pages the same parts with Back and Next.
public struct WhatsNewSheet: View {
    public struct Feature: Identifiable {
        public let id: String
        public let title: Text
        public let detail: Text
        public let systemImage: String
        public let color: Color
        public let open: (() -> Void)?

        public init(id: String, title: Text, detail: Text, systemImage: String, color: Color, open: (() -> Void)? = nil) {
            self.id = id
            self.title = title
            self.detail = detail
            self.systemImage = systemImage
            self.color = color
            self.open = open
        }
    }

    /// The art at the top: a full-color tile with one symbol that plays once as the sheet
    /// arrives, or several that take turns, as a short loop. Still with Reduce Motion.
    public struct Hero {
        public let systemImages: [String]
        public let color: Color

        public init(systemImage: String, color: Color) {
            self.init(systemImages: [systemImage], color: color)
        }

        public init(systemImages: [String], color: Color) {
            precondition(!systemImages.isEmpty, "A hero needs at least one symbol")
            self.systemImages = systemImages
            self.color = color
        }
    }

    /// A row that opens more: a page in the app (›) or a web page in Safari (↗), rule 10.
    public struct LinkRow: Identifiable {
        public enum Destination {
            case page(() -> Void)
            case web(URL)
        }

        public let id: String
        public let title: Text
        public let systemImage: String
        public let destination: Destination

        public init(id: String, title: Text, systemImage: String, destination: Destination) {
            self.id = id
            self.title = title
            self.systemImage = systemImage
            self.destination = destination
        }
    }

    /// A line under the features with its symbol: what stays on the device at a first launch
    /// (rule 26), or what a Beta feature can't do yet.
    public struct Note {
        public let text: Text
        public let systemImage: String

        public init(_ text: Text, systemImage: String) {
            self.text = text
            self.systemImage = systemImage
        }
    }

    /// The widest the content grows on iPad and in landscape, so lines stay readable.
    static let readableWidth: CGFloat = 560

    private let title: Text
    private let subtitle: Text?
    private let hero: Hero?
    private let features: [Feature]
    private let links: [LinkRow]
    private let note: Note?
    private let openTitle: Text
    private let continueTitle: Text
    private let secondary: FlowAction?
    private let onContinue: () -> Void
    @State private var shown = false

    /// - Parameters:
    ///   - subtitle: a line under the title: the version after an update, or what the app is for.
    ///   - secondary: the quieter choice under Continue, drawn as text: "Not Now".
    public init(title: Text, subtitle: Text? = nil, hero: Hero? = nil, features: [Feature], links: [LinkRow] = [],
                note: Note? = nil, openTitle: Text, continueTitle: Text, secondary: FlowAction? = nil,
                onContinue: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.hero = hero
        self.features = features
        self.links = links
        self.note = note
        self.openTitle = openTitle
        self.continueTitle = continueTitle
        self.secondary = secondary
        self.onContinue = onContinue
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                FlowHeader(hero: hero, title: title, subtitle: subtitle)
                    .padding(.top, Tokens.Spacing.xxl)
                ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                    FeatureRow(feature: feature, openTitle: openTitle)
                        .revealed(shown, order: index)
                }
                if !links.isEmpty {
                    LinkRows(links: links)
                        .revealed(shown, order: features.count)
                }
                if let note {
                    NoteRow(note: note)
                        .revealed(shown, order: features.count + 1)
                }
            }
            .padding(.horizontal, Tokens.Spacing.xl)
            .padding(.bottom, Tokens.Spacing.l)
            .frame(maxWidth: Self.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) {
            FlowButtons(primary: FlowAction(continueTitle, action: onContinue), secondary: secondary)
        }
        .onAppear { shown = true }
    }
}

// MARK: - The parts, shared with the welcome pager and the intro card

/// The hero, the title and the subtitle, centered.
struct FlowHeader: View {
    let hero: WhatsNewSheet.Hero?
    let title: Text
    let subtitle: Text?

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            if let hero { HeroArt(hero: hero) }
            title
                .textRole(.title)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                subtitle
                    .textRole(.body)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// A full-color tile at hero size: one symbol bounces once as it arrives, several take turns
/// (rules 36 and 38). Still, on its first symbol, with Reduce Motion (rule 39).
struct HeroArt: View {
    let hero: WhatsNewSheet.Hero
    @ScaledMetric(relativeTo: .largeTitle) private var side: Double = 96
    @Environment(\.forgeMotion) private var motion
    @State private var index = 0
    @State private var bounces = 0

    var body: some View {
        Image(systemName: hero.systemImages[index % hero.systemImages.count])
            .font(.system(size: side * 0.48, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.white)
            .contentTransition(.symbolEffect(.replace.downUp))
            .symbolEffect(.bounce, options: .nonRepeating, value: bounces)
            .frame(width: side, height: side)
            .background(hero.color.gradient, in: .rect(cornerRadius: side * 0.26))
            .accessibilityHidden(true)
            .task(id: motion) {
                index = 0
                guard let animation = motion.resolve(.forge(duration: Tokens.Motion.Duration.slow)) else { return }
                try? await Task.sleep(for: .seconds(motion.duration(Tokens.Motion.Duration.slow)))
                bounces += 1
                guard hero.systemImages.count > 1 else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(motion.duration(Tokens.Motion.Duration.slow * 5)))
                    guard !Task.isCancelled else { return }
                    withAnimation(animation) { index += 1 }
                }
            }
    }
}

/// A feature: a `Label` with its full-color tile, title and one line (`FeatureLabelStyle`),
/// and Open when it has one.
struct FeatureRow: View {
    let feature: WhatsNewSheet.Feature
    let openTitle: Text?
    var tileSize: IconTile.Size = .regular
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.l))
        layout {
            Label {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    feature.title.textRole(.header).font(.headline)
                    feature.detail.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                IconTile(systemImage: feature.systemImage, color: feature.color, size: tileSize)
            }
            .labelStyle(FeatureLabelStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
            if let open = feature.open, let openTitle {
                Button(action: open) { openTitle.textRole(.button) }.actionButton(.secondary)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// A label with a tile for its icon: the tile beside the words, or above them at the
/// accessibility text sizes, where a row has no room for both (rule 44).
struct FeatureLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        FeatureLabel(configuration: configuration)
    }

    private struct FeatureLabel: View {
        let configuration: LabelStyleConfiguration
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.l))
            layout {
                configuration.icon
                configuration.title
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Learn More rows in a grouped card: › for a page in the app, ↗ for Safari (rule 10).
struct LinkRows: View {
    let links: [WhatsNewSheet.LinkRow]
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(links.enumerated()), id: \.element.id) { index, link in
                if index > 0 { Divider().padding(.leading, Tokens.Spacing.l) }
                Button {
                    switch link.destination {
                    case .page(let open): open()
                    case .web(let url): openURL(url)
                    }
                } label: {
                    HStack(spacing: Tokens.Spacing.m) {
                        Label { link.title.textRole(.body) } icon: { Image(systemName: link.systemImage) }
                            .foregroundStyle(.tint)
                        Spacer(minLength: 0)
                        Image(systemName: link.isWeb ? "arrow.up.right" : "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
                .buttonStyle(LinkRowButtonStyle())
                .accessibilityAddTraits(link.isWeb ? .isLink : .isButton)
            }
        }
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
    }
}

/// A row in a grouped card, the way a list row behaves: full width, at least 44 points tall, and
/// highlighted with iOS's fill while it's pressed.
struct LinkRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget, alignment: .leading)
            .contentShape(.rect)
            .background(configuration.isPressed ? AnyShapeStyle(.fill) : AnyShapeStyle(.clear))
    }
}

private extension WhatsNewSheet.LinkRow {
    var isWeb: Bool {
        if case .web = destination { return true }
        return false
    }
}

/// The note: a `Label` with its symbol in the tint and the words in the footnote style.
struct NoteRow: View {
    let note: WhatsNewSheet.Note

    var body: some View {
        Label {
            note.text
                .textRole(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: note.systemImage)
                .foregroundStyle(.tint)
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Rises and fades in after the parts before it, once, as a flow first shows (00-phase-0's
    /// "Moments"); all at once with Reduce Motion.
    func revealed(_ shown: Bool, order: Int) -> some View {
        opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : Tokens.Spacing.l)
            .paced(.forge(duration: Tokens.Motion.Duration.slow).delay(Double(order) * Tokens.Motion.Duration.quick / 2),
                   value: shown)
    }
}

#Preview("What's New") {
    WhatsNewSheet(title: Text(verbatim: "What's New"), subtitle: Text(verbatim: "Thingforge 1.2"),
                  hero: .init(systemImages: ["printer.fill", "cube.fill", "checkmark.seal.fill"], color: .orange),
                  features: [
                      .init(id: "measure", title: Text(verbatim: "Measure"), detail: Text(verbatim: "Measure a part with the camera."),
                            systemImage: "ruler.fill", color: .orange),
                      .init(id: "scan", title: Text(verbatim: "Scan"), detail: Text(verbatim: "Turn photos into a model."),
                            systemImage: "camera.viewfinder", color: .blue),
                  ],
                  links: [.init(id: "notes", title: Text(verbatim: "Release Notes"), systemImage: "doc.text",
                                destination: .page {})],
                  note: .init(Text(verbatim: "Scans stay on this iPhone."), systemImage: "lock.fill"),
                  openTitle: Text(verbatim: "Open"), continueTitle: Text(verbatim: "Continue"),
                  secondary: FlowAction(Text(verbatim: "Not Now")) {}) {}
}
