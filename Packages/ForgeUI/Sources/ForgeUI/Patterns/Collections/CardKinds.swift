// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The kinds of content card: model, printer, editorial, stat, action, media, rows and summary.
// Each takes plain values and its art as a view, and reads its size from `cardSize(_:)`. None
// draws its own surface (rule 50): stat, action, rows and summary are group boxes in the card
// style; model, printer, editorial and media are the label of a link or button with
// `.buttonStyle(.card)`. States, pins and selection go on from outside (`cardState`,
// `pinnedMark`, `selectionMark`).

// MARK: - Model card

/// How a model sits on a printer's bed.
public enum PrinterFit: String, CaseIterable, Identifiable, Sendable {
    case fits, tight, tooBig
    public var id: String { rawValue }
}

/// A model in a grid or shelf: its picture, name, source, whether it fits your printer, and
/// its other marks (a license, a material).
public struct ModelCard<Art: View>: View {
    private let title: Text
    private let source: Text
    private let fit: (PrinterFit, Text)?
    private let marks: [CardMark]
    private let art: Art
    @Environment(\.cardSize) private var size

    /// - Parameters:
    ///   - fit: How it fits, and the printer it was checked against.
    public init(title: Text, source: Text, fit: (PrinterFit, printer: Text)? = nil, marks: [CardMark] = [],
                @ViewBuilder art: () -> Art) {
        self.title = title
        self.source = source
        self.fit = fit.map { ($0.0, $0.printer) }
        self.marks = marks
        self.art = art()
    }

    public var body: some View {
        ArtCardLayout(art: art) {
            // As tall as with a title that takes all its lines, so cards side by side match; a
            // shorter title leaves the room under the marks, not between it and the source. Over
            // full-bleed art, the art's shape sets the height and the words keep to its edge.
            words(reservesTitleLines: size != .fullBleed)
                .hidden()
                .overlay(alignment: .topLeading) { words(reservesTitleLines: false) }
        }
        .accessibilityElement(children: .combine)
    }

    private func words(reservesTitleLines: Bool) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            title.textRole(.header).font(size.titleFont).lineLimit(size.titleLines, reservesSpace: reservesTitleLines)
            source.textRole(.body).font(size == .compact ? .caption : .subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if !allMarks.isEmpty {
                CardMarks(allMarks).padding(.top, Tokens.Spacing.xxs)
            }
        }
    }

    private var allMarks: [CardMark] {
        guard let fit else { return marks }
        return [Self.mark(fit.0, printer: fit.1)] + marks
    }

    /// The fit as a card mark: a symbol and words, colored by how well it fits.
    public static func mark(_ fit: PrinterFit, printer: Text) -> CardMark {
        switch fit {
        case .fits:
            CardMark(id: "fit", title: Text("Fits \(printer)", bundle: .module, comment: "Card mark: the model fits the printer"),
                     systemImage: "checkmark.circle", tone: .positive)
        case .tight:
            CardMark(id: "fit", title: Text("Tight on \(printer)", bundle: .module, comment: "Card mark: the model only just fits"),
                     systemImage: "arrow.down.left.and.arrow.up.right", tone: .caution)
        case .tooBig:
            CardMark(id: "fit", title: Text("Too big for \(printer)", bundle: .module, comment: "Card mark: the model doesn't fit"),
                     systemImage: "xmark.circle", tone: .caution)
        }
    }
}

// MARK: - Printer card

/// A printer at a glance: its camera, name, state, the job's progress and time left.
public struct PrinterCard<Camera: View>: View {
    private let name: Text
    private let detail: Text?
    private let state: PrinterStateBadge.State
    private let progress: Double?
    private let job: Text?
    private let timeLeft: Text?
    private let isLive: Bool
    private let camera: Camera
    @Environment(\.cardSize) private var size

    /// - Parameters:
    ///   - detail: A line under the name: the printer's model or connector.
    ///   - progress: The job's progress from 0 to 1, while one runs.
    ///   - isLive: Marks the camera Live (`LiveMark`); false for a still.
    public init(name: Text, detail: Text? = nil, state: PrinterStateBadge.State, progress: Double? = nil, job: Text? = nil,
                timeLeft: Text? = nil, isLive: Bool = true, @ViewBuilder camera: () -> Camera) {
        self.name = name
        self.detail = detail
        self.state = state
        self.progress = progress
        self.job = job
        self.timeLeft = timeLeft
        self.isLive = isLive
        self.camera = camera()
    }

    public var body: some View {
        Group {
            if size == .compact {
                words.padding(Tokens.Spacing.m).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ArtCardLayout(aspect: size == .large ? 4 / 3 : 16 / 9, art: cameraView) { words }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var cameraView: some View {
        camera.overlay(alignment: .topLeading) {
            if isLive && state != .offline { LiveMark().padding(Tokens.Spacing.s) }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                name.textRole(.header).font(size.titleFont).lineLimit(size.titleLines)
                if let detail, size != .compact {
                    detail.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            PrinterStateBadge(state, detail: progress.map { Text($0, format: .percent.precision(.fractionLength(0))) })
            if let progress {
                ProgressView(value: progress)
                    .tint(state == .paused ? Color(Tokens.Color.Job.paused) : Color(Tokens.Color.Job.inProgress))
                    .accessibilityHidden(true)
            }
            if job != nil || timeLeft != nil {
                HStack(spacing: Tokens.Spacing.s) {
                    job?.textRole(.body).lineLimit(1)
                    Spacer(minLength: 0)
                    timeLeft?.textRole(.number).monospacedDigit().lineLimit(1)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Editorial card

/// A story: a big picture, a kicker and a headline, which opens into its page.
public struct EditorialCard<Art: View>: View {
    private let eyebrow: Text
    private let headline: Text
    private let summary: Text?
    private let art: Art
    @Environment(\.cardSize) private var size
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(eyebrow: Text, headline: Text, summary: Text? = nil, @ViewBuilder art: () -> Art) {
        self.eyebrow = eyebrow
        self.headline = headline
        self.summary = summary
        self.art = art()
    }

    public var body: some View {
        ArtCardLayout(aspect: size == .large || size == .regular ? 4 / 3 : nil, art: art) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                eyebrow.textRole(.caption).font(.caption.weight(.semibold)).textCase(.uppercase)
                    .foregroundStyle(.secondary)
                headline.textRole(.title)
                    .font(size == .large || size == .fullBleed ? .title2.bold() : .headline)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
                if let summary, size != .compact {
                    summary.textRole(.body).font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : (size == .large ? 3 : 2))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Media card

/// A picture or a clip, such as a print's timelapse, with its length on it, Play over it, and
/// its words under it. Play is a control, so it's glass; the length is a label on a scrim.
/// The card is one element for VoiceOver, which offers Play as its action, so the card can be
/// the label of a link or button that opens the clip's page.
public struct MediaCard<Media: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let duration: Text?
    private let play: (() -> Void)?
    private let media: Media
    @Environment(\.cardSize) private var size

    public init(title: Text, subtitle: Text? = nil, duration: Text? = nil, play: (() -> Void)? = nil,
                @ViewBuilder media: () -> Media) {
        self.title = title
        self.subtitle = subtitle
        self.duration = duration
        self.play = play
        self.media = media()
    }

    public var body: some View {
        ArtCardLayout(aspect: size == .compact ? 1 : (size == .fullBleed ? nil : 16 / 9), art: overlaid) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                title.textRole(.header).font(size.titleFont).lineLimit(size.titleLines)
                if let subtitle {
                    subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if let play { Button(action: play) { Self.playTitle } }
        }
    }

    private static var playTitle: Text { Text("Play", bundle: .module, comment: "Plays a clip") }

    private var overlaid: some View {
        media
            .overlay(alignment: .bottomTrailing) {
                if let duration, size != .fullBleed {
                    duration.textRole(.number)
                        .font(.caption.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, Tokens.Spacing.s)
                        .padding(.vertical, Tokens.Spacing.xxs)
                        .background(.black.opacity(0.55), in: .capsule)
                        .padding(Tokens.Spacing.s)
                }
            }
            .overlay {
                if let play {
                    // Touch only: inside a card's link VoiceOver can't reach it, so the card offers
                    // Play as an action.
                    Button(action: play) {
                        Label { Self.playTitle } icon: { Image(systemName: "play.fill") }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityHidden(true)
                }
            }
    }
}

// MARK: - Action card

/// A card that offers one thing to do, such as connecting a printer or opening a companion
/// app: a full-color tile, a title, a line, and one full-width button. It can be dismissed.
public struct ActionCard: View {
    private let title: Text
    private let message: Text
    private let systemImage: String
    private let color: Color
    private let actionTitle: Text
    private let actionImage: String?
    private let action: () -> Void
    private let dismiss: (() -> Void)?

    public init(title: Text, message: Text, systemImage: String, color: Color, actionTitle: Text, actionImage: String? = nil,
                action: @escaping () -> Void, dismiss: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.color = color
        self.actionTitle = actionTitle
        self.actionImage = actionImage
        self.action = action
        self.dismiss = dismiss
    }

    public var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                HStack(alignment: .top) {
                    IconTile(systemImage: systemImage, color: color, size: .large)
                    Spacer(minLength: Tokens.Spacing.s)
                    if let dismiss {
                        Button(role: .close, action: dismiss) {
                            Label { Text("Dismiss", bundle: .module, comment: "Closes a card") } icon: { Image(systemName: "xmark") }
                                .labelStyle(.iconOnly)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.borderless)
                        .padding(.top, -Tokens.Spacing.s)
                        .padding(.trailing, -Tokens.Spacing.s)
                    }
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    title.textRole(.header).font(.headline)
                    message.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                Button(action: action) {
                    Label { actionTitle.textRole(.button) } icon: { actionImage.map { Image(systemName: $0) } }
                }
                .actionButton(.secondary, fillsWidth: true)
            }
        }
        .groupBoxStyle(.card)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Rows card

/// The rows a `RowsCard` draws, without its card: each row a `LabeledContent` drawn by
/// `.cardRow`, with a divider between them. Snippets and widgets use it on their own, since Siri
/// and the widget draw the platter (rule 51). A row that opens something is a `Button` or
/// `NavigationLink` with `.buttonStyle(.linkRow)`.
public struct CardRows<Rows: View>: View {
    private let spacing: Double
    private let inset: Double
    private let rows: Rows

    /// - Parameters:
    ///   - spacing: the space on each side of a divider. Rows drawn by `.cardRow` are 44 points
    ///     tall, so they need none; a snippet's taller rows take its own spacing.
    ///   - inset: how far each row and divider sits in from the leading and trailing edges.
    public init(spacing: Double = 0, inset: Double = 0, @ViewBuilder rows: () -> Rows) {
        self.spacing = spacing
        self.inset = inset
        self.rows = rows()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            Group(subviews: rows) { subviews in
                ForEach(subviews) { subview in
                    if subview.id != subviews.first?.id { Divider().padding(.horizontal, inset) }
                    subview
                }
            }
        }
        .labeledContentStyle(.cardRow)
        .environment(\.cardRowInset, inset)
    }
}

/// A card that holds a few rows, such as a printer's temperatures or a model's facts: its
/// `CardRows`, each row a `LabeledContent` drawn by `.cardRow`, with a divider between them. A
/// row that opens something is a `Button` or `NavigationLink` around its `LabeledContent` with
/// `.buttonStyle(.linkRow)`, which runs to the card's edges like a list row. Rows on a page that
/// can be a `List` or `Form` go there instead (rule 51).
public struct RowsCard<Rows: View>: View {
    private let title: Text?
    private let systemImage: String?
    private let color: Color
    private let rows: Rows
    @Environment(\.cardSize) private var size

    public init(_ title: Text, systemImage: String? = nil, color: Color = .gray, @ViewBuilder rows: () -> Rows) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.rows = rows()
    }

    /// Rows with no header, for a card whose rows speak for themselves.
    public init(@ViewBuilder rows: () -> Rows) {
        self.title = nil
        self.systemImage = nil
        self.color = .gray
        self.rows = rows()
    }

    // Each row insets itself, by the card's padding at its ends (`cardRowInset`) and by the same
    // space above and below in every row (`cardRowPadding`), so the first and last rows sit like
    // the rest and a link row's pressed fill runs to the card's edges.
    public var body: some View {
        let inset = size.contentPadding
        GroupBox {
            CardRows(inset: inset) { rows }
                .environment(\.cardRowPadding, Tokens.Spacing.m)
        } label: {
            if let title {
                CardHeader(title: title, subtitle: nil, systemImage: systemImage, color: color)
                    .padding([.horizontal, .top], inset)
            }
        }
        .groupBoxStyle(.card(spacing: Tokens.Spacing.s, padding: 0))
    }
}

/// A row in a card: the label's symbol in a column of its own, the label, and the value at the
/// trailing end, at least 44 points tall; the value moves under the label at the largest text
/// sizes (rule 44). A row that opens something puts its `LabeledContent` in a `Button` or
/// `NavigationLink` with `.buttonStyle(.linkRow)`, which adds the chevron (rule 10).
public struct CardRowLabeledContentStyle: LabeledContentStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        CardRowBody(configuration: configuration)
    }
}

public extension LabeledContentStyle where Self == CardRowLabeledContentStyle {
    /// A row in a card: `.labeledContentStyle(.cardRow)`.
    static var cardRow: CardRowLabeledContentStyle { CardRowLabeledContentStyle() }
}

private struct CardRowBody: View {
    let configuration: LabeledContentStyleConfiguration
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cardRowInset) private var inset
    @Environment(\.cardRowPadding) private var padding
    @Environment(\.cardRowMinHeight) private var minHeight

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xxs))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
        layout {
            configuration.label.labelStyle(CardRowLabelStyle()).textRole(.body)
            if !typeSize.isAccessibilitySize { Spacer(minLength: Tokens.Spacing.s) }
            configuration.content.textRole(.number).monospacedDigit().foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .foregroundStyle(.primary)
        .padding(.horizontal, inset ?? 0)
        .padding(.vertical, padding)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// The symbol in a column of its own, secondary unless the row gives it a color.
private struct CardRowLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.s) {
            configuration.icon
                .foregroundStyle(.secondary)
                .frame(minWidth: Tokens.Spacing.xl)
                .accessibilityHidden(true)
            configuration.title
        }
    }
}

// MARK: - Summary card

/// A result summed up, such as a slice: a header, the summary, and its actions at the bottom,
/// side by side as in a small card (rule 24).
public struct SummaryCard<Content: View, Actions: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let systemImage: String
    private let color: Color
    private let content: Content
    private let actions: Actions

    public init(_ title: Text, subtitle: Text? = nil, systemImage: String, color: Color, @ViewBuilder content: () -> Content,
                @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.color = color
        self.content = content()
        self.actions = actions()
    }

    public var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                content
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Tokens.Spacing.s) { actions }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) { actions }
                }
            }
        } label: {
            CardHeader(title: title, subtitle: subtitle, systemImage: systemImage, color: color)
        }
        .groupBoxStyle(.card)
    }
}

public extension SummaryCard where Actions == EmptyView {
    init(_ title: Text, subtitle: Text? = nil, systemImage: String, color: Color, @ViewBuilder content: () -> Content) {
        self.init(title, subtitle: subtitle, systemImage: systemImage, color: color, content: content) { EmptyView() }
    }
}

// MARK: - Shared layout

/// A card's header: a small full-color tile, its title and a line.
private struct CardHeader: View {
    let title: Text
    let subtitle: Text?
    let systemImage: String?
    let color: Color

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            if let systemImage { IconTile(systemImage: systemImage, color: color, size: .small) }
            VStack(alignment: .leading, spacing: 0) {
                title.textRole(.header).font(.headline)
                subtitle?.textRole(.body).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension CardSize {
    var titleFont: Font {
        switch self {
        case .compact: .subheadline.weight(.semibold)
        case .regular, .wide: .headline
        case .large, .fullBleed: .title3.weight(.semibold)
        }
    }
}

/// The art and the words of a card, laid out for its size: art inset above the words; beside them
/// when wide (above again at the largest text sizes); or to the card's edges with the words over
/// it on a scrim when full bleed. The card style it sits in draws the surface and clips to its
/// corners. Over the art the words are white, so their secondary text is white's second level.
struct ArtCardLayout<Art: View, Words: View>: View {
    var aspect: CGFloat?
    let art: Art
    let words: Words
    @Environment(\.cardSize) private var size
    @Environment(\.dynamicTypeSize) private var typeSize

    init(aspect: CGFloat? = nil, art: Art, @ViewBuilder words: () -> Words) {
        self.aspect = aspect
        self.art = art
        self.words = words()
    }

    var body: some View {
        if size == .fullBleed {
            // The art's shape sets the card's least height; words that need more, as at the
            // accessibility sizes, make the card taller and the art fills it, so they wrap rather
            // than cut (UI-44).
            ZStack(alignment: .bottomLeading) {
                Color.clear.aspectRatio(aspect ?? size.artAspect, contentMode: .fit)
                words
                    .foregroundStyle(.white)
                    .padding(Tokens.Spacing.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Darkest under every line, the eyebrow included, fading only above them, so
                    // the words keep their contrast at every text size (UI-41), as the print
                    // readout's scrim does; dark enough for the secondary eyebrow's 4.5:1 over bright art.
                    .background(alignment: .bottom) {
                        MediaScrim(.bottom, strength: 0.75, fade: Tokens.Spacing.xxl)
                            .padding(.top, -Tokens.Spacing.xxl)
                    }
            }
            .background { art }
            .clipShape(ConcentricRectangle())
        } else {
            // One layout whether the words sit beside the art or under it, so the art keeps its
            // state when the text size crosses into the accessibility sizes.
            let isBeside = size == .wide && !typeSize.isAccessibilitySize
            let layout = isBeside
                ? AnyLayout(SplitLayout(fraction: 0.42, spacing: Tokens.Spacing.m))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            layout {
                box(aspect ?? size.artAspect)
                words.padding(isBeside ? Edge.Set([.vertical, .trailing]) : [.horizontal, .bottom], Tokens.Spacing.xs)
            }
            .padding(Tokens.Spacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func box(_ aspect: CGFloat) -> some View {
        Color.clear
            .aspectRatio(aspect, contentMode: .fit)
            .overlay { art }
            .clipShape(ConcentricRectangle())
    }
}

/// Two views side by side, the first taking `fraction` of the width, each as tall as it wants;
/// the pair as tall as the taller.
struct SplitLayout: Layout {
    let fraction: CGFloat
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let (lead, trail) = widths(width)
        let heights = zip(subviews, [lead, trail]).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (lead, trail) = widths(bounds.width)
        guard subviews.count >= 2 else { return }
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: lead, height: nil))
        subviews[1].place(at: CGPoint(x: bounds.minX + lead + spacing, y: bounds.minY),
                          proposal: ProposedViewSize(width: trail, height: nil))
    }

    private func widths(_ width: CGFloat) -> (CGFloat, CGFloat) {
        let lead = ((width - spacing) * fraction).rounded()
        return (lead, max(0, width - spacing - lead))
    }
}
