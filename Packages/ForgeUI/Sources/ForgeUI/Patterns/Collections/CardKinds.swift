// SPDX-License-Identifier: AGPL-3.0-only
import Charts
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
        ArtCardLayout(art: art) { onArt in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                title.textRole(.header).font(size.titleFont).lineLimit(size.titleLines)
                source.textRole(.body).font(size == .compact ? .caption : .subheadline)
                    .foregroundStyle(onArt ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                if !allMarks.isEmpty {
                    CardMarks(allMarks).padding(.top, Tokens.Spacing.xxs)
                }
            }
        }
        .accessibilityElement(children: .combine)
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
                words(onArt: false).padding(Tokens.Spacing.m).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ArtCardLayout(aspect: size == .large ? 4 / 3 : 16 / 9, art: cameraView) { onArt in
                    words(onArt: onArt)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var cameraView: some View {
        camera.overlay(alignment: .topLeading) {
            if isLive && state != .offline { LiveMark().padding(Tokens.Spacing.s) }
        }
    }

    private func words(onArt: Bool) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                name.textRole(.header).font(size.titleFont).lineLimit(size.titleLines)
                if let detail, size != .compact {
                    detail.textRole(.body).font(.subheadline)
                        .foregroundStyle(onArt ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary)).lineLimit(1)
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
                .foregroundStyle(onArt ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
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

    public init(eyebrow: Text, headline: Text, summary: Text? = nil, @ViewBuilder art: () -> Art) {
        self.eyebrow = eyebrow
        self.headline = headline
        self.summary = summary
        self.art = art()
    }

    public var body: some View {
        ArtCardLayout(aspect: size == .large || size == .regular ? 4 / 3 : nil, art: art) { onArt in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                eyebrow.textRole(.caption).font(.caption.weight(.semibold)).textCase(.uppercase)
                    .foregroundStyle(onArt ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                headline.textRole(.title)
                    .font(size == .large || size == .fullBleed ? .title2.bold() : .headline)
                    .lineLimit(3)
                if let summary, size != .compact {
                    summary.textRole(.body).font(.subheadline)
                        .foregroundStyle(onArt ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                        .lineLimit(size == .large ? 3 : 2)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Media card

/// A picture or a clip, such as a print's timelapse, with its length on it, Play over it, and
/// its words under it. Play is a control, so it's glass; the length is a label on a scrim.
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
        ArtCardLayout(aspect: size == .compact ? 1 : (size == .fullBleed ? nil : 16 / 9), art: overlaid) { onArt in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                title.textRole(.header).font(size.titleFont).lineLimit(size.titleLines)
                if let subtitle {
                    subtitle.textRole(.body).font(.subheadline)
                        .foregroundStyle(onArt ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary)).lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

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
                    Button(action: play) {
                        Label { Text("Play", bundle: .module, comment: "Plays a clip") } icon: { Image(systemName: "play.fill") }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                }
            }
    }
}

// MARK: - Stat card

/// Which way a stat moved, and whether that's good.
public struct StatTrend: Sendable {
    public enum Direction: Sendable { case up, down, flat }
    public let direction: Direction
    public let words: Text
    public let isGood: Bool

    public init(_ direction: Direction, words: Text, isGood: Bool = true) {
        self.direction = direction
        self.words = words
        self.isGood = isGood
    }
}

/// One number and its recent history: a caption with its symbol, the value and unit, how it
/// moved, and bars with a dashed average.
public struct StatCard: View {
    private let title: Text
    private let systemImage: String
    private let color: Color
    private let value: Text
    private let unit: Text?
    private let trend: StatTrend?
    private let bars: [(label: String, value: Double)]
    private let footer: Text?
    @ScaledMetric(relativeTo: .body) private var chartHeight = 72.0

    /// - Parameters:
    ///   - color: The stat's own color (filament orange, print-time blue), for its symbol,
    ///     caption and bars (rule 36).
    ///   - bars: Recent values, oldest first; the last is drawn in full color.
    ///   - footer: When it was updated, or what it covers.
    public init(title: Text, systemImage: String, color: Color, value: Text, unit: Text? = nil, trend: StatTrend? = nil,
                bars: [(label: String, value: Double)] = [], footer: Text? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.value = value
        self.unit = unit
        self.trend = trend
        self.bars = bars
        self.footer = footer
    }

    public var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xs) {
                    value.textRole(.number).font(.largeTitle.weight(.semibold)).monospacedDigit()
                        .contentTransition(.numericText())
                    unit?.textRole(.body).font(.headline).foregroundStyle(.secondary)
                }
                if let trend {
                    Label { trend.words.textRole(.body) } icon: { Image(systemName: symbol(trend.direction)) }
                        .font(.subheadline)
                        .foregroundStyle(trend.isGood ? AnyShapeStyle(Tokens.Color.Status.success) : AnyShapeStyle(.secondary))
                }
                if !bars.isEmpty {
                    chart.frame(height: chartHeight)
                }
                if let footer {
                    footer.textRole(.caption).font(.caption).foregroundStyle(.secondary)
                }
            }
        } label: {
            Label { title.textRole(.header) } icon: { Image(systemName: systemImage) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
        }
        .groupBoxStyle(.card(spacing: Tokens.Spacing.s))
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        let average = bars.map(\.value).reduce(0, +) / Double(max(bars.count, 1))
        return Chart {
            ForEach(Array(bars.enumerated()), id: \.offset) { index, bar in
                BarMark(x: .value("Label", bar.label), y: .value("Value", bar.value))
                    .foregroundStyle(index == bars.count - 1 ? color : color.opacity(0.35))
                    .cornerRadius(Tokens.Radius.s / 2)
            }
            RuleMark(y: .value("Average", average))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [Tokens.Spacing.xs, Tokens.Spacing.xs - 1]))
                .foregroundStyle(.secondary)
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in AxisValueLabel().font(.caption2) }
        }
    }

    private func symbol(_ direction: StatTrend.Direction) -> String {
        switch direction {
        case .up: "arrow.up.right"
        case .down: "arrow.down.right"
        case .flat: "arrow.right"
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
                        Button(action: dismiss) {
                            Label { Text("Dismiss", bundle: .module, comment: "Closes a card") } icon: { Image(systemName: "xmark") }
                                .labelStyle(.iconOnly)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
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

/// A card that holds a few rows, such as a printer's temperatures or a model's facts: each row a
/// `LabeledContent`, drawn by `.cardRow`, with a divider between them. Rows on a page that can be
/// a `List` or `Form` go there instead (rule 51).
public struct RowsCard<Rows: View>: View {
    private let title: Text?
    private let systemImage: String?
    private let color: Color
    private let rows: Rows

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

    public var body: some View {
        GroupBox {
            VStack(spacing: 0) {
                Group(subviews: rows) { subviews in
                    ForEach(subviews) { subview in
                        if subview.id != subviews.first?.id { Divider() }
                        subview
                    }
                }
            }
            .labeledContentStyle(.cardRow)
        } label: {
            if let title { CardHeader(title: title, subtitle: nil, systemImage: systemImage, color: color) }
        }
        .groupBoxStyle(.card(spacing: Tokens.Spacing.s))
    }
}

/// A row in a card: the label's symbol in a column of its own, the label, and the value at the
/// trailing end, at least 44 points tall; the value moves under the label at the largest text
/// sizes (rule 44). `.cardLinkRow` adds the chevron of a row that opens something (rule 10), for
/// a `LabeledContent` in a `Button` or `NavigationLink`.
public struct CardRowLabeledContentStyle: LabeledContentStyle {
    private let opensSomething: Bool

    public init(opensSomething: Bool = false) {
        self.opensSomething = opensSomething
    }

    public func makeBody(configuration: Configuration) -> some View {
        CardRowBody(configuration: configuration, opensSomething: opensSomething)
    }
}

public extension LabeledContentStyle where Self == CardRowLabeledContentStyle {
    /// A row in a card: `.labeledContentStyle(.cardRow)`.
    static var cardRow: CardRowLabeledContentStyle { CardRowLabeledContentStyle() }
    /// A row in a card that opens something, with a chevron: `.labeledContentStyle(.cardLinkRow)`.
    static var cardLinkRow: CardRowLabeledContentStyle { CardRowLabeledContentStyle(opensSomething: true) }
}

private struct CardRowBody: View {
    let configuration: LabeledContentStyleConfiguration
    let opensSomething: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xxs))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
        HStack(spacing: Tokens.Spacing.s) {
            layout {
                configuration.label.labelStyle(CardRowLabelStyle()).textRole(.body)
                if !typeSize.isAccessibilitySize { Spacer(minLength: Tokens.Spacing.s) }
                configuration.content.textRole(.number).monospacedDigit().foregroundStyle(.secondary)
            }
            if opensSomething {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .font(.subheadline)
        .foregroundStyle(.primary)
        .frame(minHeight: Tokens.Size.hitTarget)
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
/// corners. `words` is told whether it sits on the art, to draw itself in white.
struct ArtCardLayout<Art: View, Words: View>: View {
    var aspect: CGFloat?
    let art: Art
    let words: (Bool) -> Words
    @Environment(\.cardSize) private var size
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast

    init(aspect: CGFloat? = nil, art: Art, @ViewBuilder words: @escaping (Bool) -> Words) {
        self.aspect = aspect
        self.art = art
        self.words = words
    }

    var body: some View {
        switch size {
        case .fullBleed:
            box(aspect ?? size.artAspect)
                .overlay(alignment: .bottomLeading) {
                    words(true)
                        .foregroundStyle(.white)
                        .padding(Tokens.Spacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(alignment: .bottom) {
                            LinearGradient(colors: [.clear, .black.opacity(contrast == .increased ? 0.85 : 0.6)],
                                           startPoint: .top, endPoint: .bottom)
                                .padding(.top, -Tokens.Spacing.xxl)
                        }
                }
        case .wide where !typeSize.isAccessibilitySize:
            SplitLayout(fraction: 0.42, spacing: Tokens.Spacing.m) {
                box(aspect ?? size.artAspect)
                words(false).padding(.vertical, Tokens.Spacing.xs).padding(.trailing, Tokens.Spacing.xs)
            }
            .padding(Tokens.Spacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                box(aspect ?? size.artAspect)
                words(false).padding(.horizontal, Tokens.Spacing.xs).padding(.bottom, Tokens.Spacing.xs)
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
