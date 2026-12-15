// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// Rich rows, so lists aren't boring (forge `docs/plans/polish/phase-0/gallery.md`, pattern 2).
// Each is a row's content for a `List`: the list draws the row, its separators, selection and
// chevron, and the screen adds `.swipeActions` and `.contextMenu` to it, which every rich row
// takes. Artwork is the caller's view, clipped to the row's shape. At accessibility text sizes
// each one stacks rather than squeezing its words (rule 44).

/// The best match at the top of results: large artwork, a kind, the title and subtitle, and
/// one button that does the obvious thing (Open, Print, Download).
public struct TopResultRow<Artwork: View, Action: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let kind: Text?
    private let artwork: Artwork
    private let action: Action
    @ScaledMetric(relativeTo: .title) private var side = Tokens.Size.thumbnail * 2
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - kind: A small word over the title: "Model", "Printer", "Filament".
    ///   - action: One button, styled with `actionButton(_:)`; a bordered button takes only its own taps in a list row.
    public init(_ title: Text, subtitle: Text? = nil, kind: Text? = nil, @ViewBuilder artwork: () -> Artwork,
                @ViewBuilder action: () -> Action) {
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.artwork = artwork()
        self.action = action()
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.m))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.l))
        layout {
            artwork
                .frame(width: side, height: side)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                if let kind {
                    kind.textRole(.caption).font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                }
                title.textRole(.header).font(.title3.weight(.semibold)).lineLimit(2)
                if let subtitle { subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                action
                    .padding(.top, Tokens.Spacing.xs)
            }
        }
        .padding(.vertical, Tokens.Spacing.s)
    }
}

/// A value worth watching: its label, a big value with its unit and trend, and a sparkline of
/// its recent values.
public struct StatRow: View {
    private let label: Text
    private let value: Text
    private let unit: Text?
    private let trend: MetricTrend?
    private let history: [Double]
    private let tint: Color
    private let rolling: Double?
    @ScaledMetric(relativeTo: .body) private var sparkWidth = Tokens.Size.thumbnail * 2
    @ScaledMetric(relativeTo: .body) private var sparkHeight = Tokens.Size.thumbnail
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - tint: The color of what's measured, for the sparkline.
    ///   - rolling: The number behind `value`, so its digits roll the right way.
    public init(_ label: Text, value: Text, unit: Text? = nil, trend: MetricTrend? = nil, history: [Double] = [],
                tint: Color, rolling: Double? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
        self.trend = trend
        self.history = history
        self.tint = tint
        self.rolling = rolling
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.m))
        layout {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                label.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xxs) {
                    value.textRole(.number).font(.title2.weight(.semibold)).rollingNumber(rolling ?? 0)
                    if let unit { unit.textRole(.caption).font(.subheadline).foregroundStyle(.secondary) }
                }
                if let trend { TrendLabel(trend: trend) }
            }
            .accessibilityElement(children: .combine)
            if !typeSize.isAccessibilitySize { Spacer(minLength: Tokens.Spacing.s) }
            if history.count > 1 {
                Sparkline(history, tint: tint)
                    .frame(width: typeSize.isAccessibilitySize ? nil : sparkWidth, height: sparkHeight)
            }
        }
    }
}

/// A job under way: its title, a bar, how far along it is and the time left, with Pause or
/// Resume at the trailing end.
public struct ProgressRow<Artwork: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let progress: Double
    private let timeLeft: Text?
    private let isPaused: Bool
    private let tint: Color?
    private let onPauseResume: (() -> Void)?
    private let artwork: Artwork
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.thumbnail
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - progress: The fraction done, 0 to 1.
    ///   - tint: The bar's color; nil is the in-progress or paused job color.
    ///   - onPauseResume: Pauses or resumes; nil hides the button, for a job that can't pause.
    public init(_ title: Text, subtitle: Text? = nil, progress: Double, timeLeft: Text? = nil, isPaused: Bool = false,
                tint: Color? = nil, onPauseResume: (() -> Void)? = nil, @ViewBuilder artwork: () -> Artwork) {
        self.title = title
        self.subtitle = subtitle
        self.progress = min(max(progress, 0), 1)
        self.timeLeft = timeLeft
        self.isPaused = isPaused
        self.tint = tint
        self.onPauseResume = onPauseResume
        self.artwork = artwork()
    }

    public var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            if !typeSize.isAccessibilitySize {
                artwork
                    .frame(width: side, height: side)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                title.textRole(.header).font(.headline).lineLimit(1)
                ProgressView(value: progress)
                    .tint(tint ?? (isPaused ? Color(Tokens.Color.Job.paused) : Color(Tokens.Color.Job.inProgress)))
                    .paced(.forge(duration: Tokens.Motion.Duration.slow), value: progress)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        detail
                        Spacer(minLength: Tokens.Spacing.s)
                        timeLeft?.textRole(.number).contentTransition(.numericText())
                    }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        detail
                        timeLeft?.textRole(.number).contentTransition(.numericText())
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            if let onPauseResume {
                Button(action: onPauseResume) {
                    Label(isPaused ? Self.resumeTitle : Self.pauseTitle, systemImage: isPaused ? "play.fill" : "pause.fill")
                        .labelStyle(.iconOnly)
                        .contentTransition(.symbolEffect(.replace))
                        .font(.body.weight(.semibold))
                        .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                        .background(.fill.tertiary, in: .circle)
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private var detail: some View {
        HStack(spacing: Tokens.Spacing.xs) {
            Text(progress, format: .percent.precision(.fractionLength(0))).textRole(.number).rollingNumber(progress)
            if let subtitle {
                Text(verbatim: "·").accessibilityHidden(true)
                subtitle.textRole(.caption)
            }
        }
        .lineLimit(1)
    }

    private static var pauseTitle: String { String(localized: "Pause", bundle: .module, comment: "Progress row: pause the job") }
    private static var resumeTitle: String { String(localized: "Resume", bundle: .module, comment: "Progress row: resume the job") }
}

/// A chip of metadata under a row's title: a material, a time, a license.
public struct RowChip: Identifiable {
    public let id: String
    public var title: Text
    public var systemImage: String?
    /// The chip's color, for a thing's own color (a filament's); nil is secondary.
    public var tint: Color?

    public init(id: String, title: Text, systemImage: String? = nil, tint: Color? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
    }
}

/// A thing with a picture: a thumbnail, the title and a line, and its metadata as chips that
/// wrap onto more lines when they don't fit.
public struct MediaRow<Thumbnail: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let chips: [RowChip]
    private let thumbnail: Thumbnail
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.thumbnail * 1.5
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: Text, subtitle: Text? = nil, chips: [RowChip] = [], @ViewBuilder thumbnail: () -> Thumbnail) {
        self.title = title
        self.subtitle = subtitle
        self.chips = chips
        self.thumbnail = thumbnail()
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Tokens.Spacing.m))
        layout {
            thumbnail
                .frame(width: side, height: side)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                title.textRole(.header).font(.headline).lineLimit(2)
                if let subtitle { subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                if !chips.isEmpty {
                    FlowLayout(spacing: Tokens.Spacing.xs, lineSpacing: Tokens.Spacing.xs) {
                        ForEach(chips) { chip in
                            Label {
                                chip.title.textRole(.caption)
                            } icon: {
                                if let systemImage = chip.systemImage { Image(systemName: systemImage) }
                            }
                            .labelStyle(ChipLabelStyle(hasIcon: chip.systemImage != nil))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(chip.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.secondary))
                            .padding(.horizontal, Tokens.Spacing.s)
                            .padding(.vertical, Tokens.Spacing.xxs)
                            .background(.fill.tertiary, in: .capsule)
                        }
                    }
                }
            }
        }
        .padding(.vertical, Tokens.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

private struct ChipLabelStyle: LabelStyle {
    let hasIcon: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.xxs) {
            if hasIcon { configuration.icon }
            configuration.title
        }
        .lineLimit(1)
    }
}

/// A row in the settings style: a full-color icon tile, the title (and a line under it), and its
/// value. Put it in a `NavigationLink` for the chevron, or leave it bare for a read-only value
/// (rule 10).
public struct IconTileRow: View {
    private let title: Text
    private let subtitle: Text?
    private let value: Text?
    private let systemImage: String
    private let color: Color

    /// - Parameter color: The thing's identity color (rule 36).
    public init(_ title: Text, subtitle: Text? = nil, value: Text? = nil, systemImage: String, color: Color) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        LabeledContent {
            if let value { value.textRole(.body).contentTransition(.numericText()) }
        } label: {
            Label {
                title.textRole(.body)
                if let subtitle { subtitle.textRole(.caption) }
            } icon: {
                IconTile(systemImage: systemImage, color: color, size: .small)
            }
        }
    }
}

/// A place in a ranking: its number, artwork, and two lines.
public struct RankedRow<Artwork: View, Trailing: View>: View {
    private let rank: Int
    private let title: Text
    private let subtitle: Text?
    private let artwork: Artwork
    private let trailing: Trailing
    @ScaledMetric(relativeTo: .title2) private var rankWidth = Tokens.Spacing.xxl
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.thumbnail

    public init(rank: Int, _ title: Text, subtitle: Text? = nil, @ViewBuilder artwork: () -> Artwork,
                @ViewBuilder trailing: () -> Trailing) {
        self.rank = rank
        self.title = title
        self.subtitle = subtitle
        self.artwork = artwork()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Text(rank, format: .number)
                .textRole(.number)
                .font(.title2.weight(.bold))
                .foregroundStyle(rank <= 3 ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                .monospacedDigit()
                .frame(minWidth: rankWidth, alignment: .center)
                .accessibilityLabel(Text(String(localized: "Number \(rank)", bundle: .module, comment: "Ranked row: the place in the ranking")))
            artwork
                .frame(width: side, height: side)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                title.textRole(.header).font(.headline).lineLimit(2)
                if let subtitle { subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 0)
            trailing
        }
        .accessibilityElement(children: .combine)
    }
}

public extension RankedRow where Trailing == EmptyView {
    init(rank: Int, _ title: Text, subtitle: Text? = nil, @ViewBuilder artwork: () -> Artwork) {
        self.init(rank: rank, title, subtitle: subtitle, artwork: artwork) { EmptyView() }
    }
}

/// Something with a live state: its artwork, title and detail, and the state's badge, whose
/// detail rolls in place. At accessibility text sizes the badge moves under the title.
public struct StatusRow<Artwork: View>: View {
    private let title: Text
    private let detail: Text?
    private let state: PrinterStateBadge.State
    private let stateLabel: Text?
    private let stateDetail: Text?
    private let rolling: Double?
    private let artwork: Artwork
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.thumbnail
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - stateDetail: The badge's detail: progress, a temperature.
    ///   - rolling: The number behind `stateDetail`.
    public init(_ title: Text, detail: Text? = nil, state: PrinterStateBadge.State, stateLabel: Text? = nil,
                stateDetail: Text? = nil, rolling: Double? = nil, @ViewBuilder artwork: () -> Artwork) {
        self.title = title
        self.detail = detail
        self.state = state
        self.stateLabel = stateLabel
        self.stateDetail = stateDetail
        self.rolling = rolling
        self.artwork = artwork()
    }

    public var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            artwork
                .frame(width: side, height: side)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                title.textRole(.header).font(.headline).lineLimit(2)
                if let detail { detail.textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                if typeSize.isAccessibilitySize { badge }
            }
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: Tokens.Spacing.s)
                badge
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var badge: some View {
        PrinterStateBadge(state, label: stateLabel, detail: stateDetail, rolling: rolling).fixedSize()
    }
}

/// An image card inside a list: the picture across the top, then the title and a line, on a
/// solid card (rule 33). Give the row `listCardRow()` so the card stands on the page instead of
/// inside a row.
public struct ImageCardRow<Picture: View, Footer: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let picture: Picture
    private let footer: Footer
    @ScaledMetric(relativeTo: .body) private var pictureHeight = Tokens.Size.thumbnail * 3.5

    public init(_ title: Text, subtitle: Text? = nil, @ViewBuilder picture: () -> Picture, @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.subtitle = subtitle
        self.picture = picture()
        self.footer = footer()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            picture
                .frame(maxWidth: .infinity)
                .frame(height: pictureHeight)
                .clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                title.textRole(.header).font(.headline)
                if let subtitle { subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary) }
                footer
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Backdrop.groupedSurface)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
    }
}

public extension ImageCardRow where Footer == EmptyView {
    init(_ title: Text, subtitle: Text? = nil, @ViewBuilder picture: () -> Picture) {
        self.init(title, subtitle: subtitle, picture: picture) { EmptyView() }
    }
}

public extension View {
    /// Lets a card stand in a list as itself: no row background or separators, and no insets
    /// beyond the list's own margins, so its edges line up with the sections around it.
    func listCardRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: Tokens.Spacing.xs, leading: 0, bottom: Tokens.Spacing.xs, trailing: 0))
    }
}
