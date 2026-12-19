// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The big live card at the top of a page (forge `docs/plans/ui-overhaul/phase-0/gallery.md`,
/// pattern 7): the state, a big value, time left, a progress ring or bar, metric chips, and the
/// primary and secondary actions. Values roll in place as they change, the ring fills
/// smoothly, and the state's symbol moves and plays its haptic when the state changes
/// (`PrinterStateSymbol`).
///
/// It's a `GroupBox` drawn as a card (`CardGroupBoxStyle`, rule 33), its surface washed with the
/// state's color at its top through `backgroundStyle(_:)`, so the page reads its state at a
/// glance; the state is also in words and a symbol (rule 42). At accessibility text sizes the
/// ring sits above the words and the actions stack (rule 44).
///
/// It takes plain values. Pass the metrics as `MetricChip`s and the actions as buttons styled
/// with `actionButton(_:)`: primary for the one main action (rule 23).
public struct StatusHero<Metrics: View, Actions: View>: View {
    public typealias Style = StatusHeroLayout

    private let state: PrinterStateBadge.State
    private let title: Text
    private let subtitle: Text?
    private let stateLabel: Text?
    private let value: Text?
    private let rolling: Double?
    private let progress: Double?
    private let progressTint: Color?
    private let timeLeft: Text?
    private let message: Text?
    private let style: Style
    private let haptics: Bool
    private let metrics: Metrics
    private let actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.forgeMotion) private var motion
    @ScaledMetric(relativeTo: .title) private var ringSide = Tokens.Size.thumbnail * 2.5
    @ScaledMetric(relativeTo: .body) private var compactRingSide = Tokens.Size.thumbnail

    /// - Parameters:
    ///   - state: The printer's state, which picks the color, symbol and words.
    ///   - title: What's printing, or the printer when nothing is.
    ///   - subtitle: The line under it: the printer, the layer.
    ///   - stateLabel: Replaces the state's word when the page knows more ("Starting up").
    ///   - value: The big value; nil shows the progress as a percentage, or the state's symbol
    ///     where there's no progress worth a number (ready, finished, failed, not connected).
    ///   - rolling: The number behind `value`, so its digits roll the right way.
    ///   - progress: The fraction done, 0 to 1, for the ring or bar; nil draws an empty track.
    ///   - progressTint: The ring's color; nil is the state's (heating passes the heat scale's).
    ///   - timeLeft: "1 h 12 min left", "Finished at 14:20".
    ///   - message: A line that needs reading: why it failed, when it was last seen.
    ///   - haptics: Plays the state's haptic when it changes; on for the printer the page is about.
    public init(state: PrinterStateBadge.State, title: Text, subtitle: Text? = nil, stateLabel: Text? = nil,
                value: Text? = nil, rolling: Double? = nil, progress: Double? = nil, progressTint: Color? = nil,
                timeLeft: Text? = nil, message: Text? = nil, style: Style = .ring, haptics: Bool = true,
                @ViewBuilder metrics: () -> Metrics, @ViewBuilder actions: () -> Actions) {
        self.state = state
        self.title = title
        self.subtitle = subtitle
        self.stateLabel = stateLabel
        self.value = value
        self.rolling = rolling
        self.progress = progress.map { min(max($0, 0), 1) }
        self.progressTint = progressTint
        self.timeLeft = timeLeft
        self.message = message
        self.style = style
        self.haptics = haptics
        self.metrics = metrics()
        self.actions = actions()
    }

    public var body: some View {
        GroupBox {
            switch style {
            case .ring: ringLayout
            case .bar: barLayout
            case .compact: compactLayout
            }
        }
        .groupBoxStyle(.card(spacing: 0, padding: style == .compact ? Tokens.Spacing.m : Tokens.Spacing.l,
                             cornerRadius: style == .compact ? Tokens.Radius.l : Tokens.Radius.xl))
        .backgroundStyle(wash)
        .printerStateFeedback(state, isEnabled: haptics)
        .accessibilityElement(children: .contain)
    }

    /// The grouped surface with the state's color over its top, fading out toward the bottom.
    private var wash: LinearGradient {
        let surface = Backdrop.groupedSurface
        return LinearGradient(colors: [surface.mix(with: stateColor, by: 0.16, in: .device), surface],
                              startPoint: .top, endPoint: .bottom)
    }

    // MARK: Layouts

    private var ringLayout: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            header
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.l))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.l))
            layout {
                ring(side: ringSide) { bigValue(font: .title.weight(.bold)) }
                titles
            }
            if let message { messageLine(message) }
            metricsAndActions
        }
    }

    private var barLayout: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            header
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    bigValue(font: .largeTitle.weight(.bold))
                    Spacer(minLength: Tokens.Spacing.s)
                    timeLeftLabel
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    bigValue(font: .largeTitle.weight(.bold))
                    timeLeftLabel
                }
            }
            ProgressView(value: progress ?? 0)
                .tint(ringTint)
                .paced(.forge(duration: Tokens.Motion.Duration.slow), value: progress)
                .accessibilityHidden(true)
            titles
            if let message { messageLine(message) }
            metricsAndActions
        }
    }

    private var compactLayout: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.m) {
                compactRing
                compactTitles
                Spacer(minLength: Tokens.Spacing.s)
                compactValue
                HStack(spacing: Tokens.Spacing.s) { actions }.labelStyle(.iconOnly)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(spacing: Tokens.Spacing.m) {
                    compactRing
                    compactValue
                }
                compactTitles
                HStack(spacing: Tokens.Spacing.s) { actions }
            }
        }
    }

    // MARK: Parts

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                PrinterStateBadge(state, label: stateLabel)
                Spacer(minLength: Tokens.Spacing.s)
                if style == .ring { timeLeftLabel }
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                PrinterStateBadge(state, label: stateLabel)
                if style == .ring { timeLeftLabel }
            }
        }
    }

    @ViewBuilder private var timeLeftLabel: some View {
        if let timeLeft {
            Label { timeLeft.textRole(.number) } icon: { Image(systemName: "clock") }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(motion.reduced ? .opacity : .numericText(countsDown: true))
                .paced(.forge(duration: Tokens.Motion.Duration.standard), value: timeLeft)
                .lineLimit(1)
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            title.textRole(.header).font(.title3.weight(.semibold)).lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                    .contentTransition(motion.reduced ? .opacity : .numericText())
                    .paced(.forge(duration: Tokens.Motion.Duration.standard), value: subtitle)
            }
        }
    }

    /// The line that needs reading, set apart in a well under the titles. The state's symbol is
    /// already in the badge and the ring, so the message carries none of its own.
    private func messageLine(_ message: Text) -> some View {
        message.textRole(.body)
            .font(.subheadline)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Tokens.Spacing.m)
            .background(stateColor.opacity(0.1), in: .rect(cornerRadius: Tokens.Radius.m))
            .transition(.opacity)
    }

    @ViewBuilder private var metricsAndActions: some View {
        if Metrics.self != EmptyView.self {
            MetricStrip { metrics }
        }
        if Actions.self != EmptyView.self {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.s) { actions }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) { actions }
            }
        }
    }

    private func ring<Inner: View>(side: Double, @ViewBuilder inner: () -> Inner) -> some View {
        ProgressRing(value: progress ?? 0, tint: ringTint) { inner() }
            .frame(width: side, height: side)
            .opacity(state == .offline ? 0.5 : 1)
    }

    @ViewBuilder private func bigValue(font: Font) -> some View {
        if let value {
            value.textRole(.number).font(font).rollingNumber(rolling ?? 0)
                .lineLimit(1).minimumScaleFactor(0.6)
        } else if showsSymbol {
            PrinterStateSymbol(state).font(font)
        } else {
            Text(progress ?? 0, format: .percent.precision(.fractionLength(0)))
                .textRole(.number).font(font).rollingNumber(progress ?? 0)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private var compactRing: some View {
        ProgressRing(value: progress ?? 0, tint: ringTint, thickness: StyleMetrics.thinRingWidth) {
            PrinterStateSymbol(state).font(.caption.weight(.semibold))
        }
        .frame(width: compactRingSide, height: compactRingSide)
    }

    private var compactTitles: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            title.textRole(.header).font(.subheadline.weight(.semibold)).lineLimit(1)
            Group {
                if let timeLeft { Text("\(stateWord) · \(timeLeft)") } else { stateWord }
            }
            .textRole(.caption).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            .contentTransition(motion.reduced ? .opacity : .numericText(countsDown: true))
            .paced(.forge(duration: Tokens.Motion.Duration.standard), value: timeLeft)
        }
    }

    @ViewBuilder private var compactValue: some View {
        if value != nil || !showsSymbol {
            bigValue(font: .title3.weight(.bold))
        }
    }

    private var showsSymbol: Bool {
        value == nil && (progress == nil || [.done, .error, .idle, .offline].contains(state))
    }

    private var stateColor: Color { Color(state.color) }

    private var stateWord: Text { stateLabel ?? Text(state.title) }

    private var ringTint: Color { progressTint ?? stateColor }
}

/// How a `StatusHero` lays out.
public enum StatusHeroLayout: String, CaseIterable, Sendable {
    /// A ring around the big value beside the title: the page's hero.
    case ring
    /// The big value over a bar, full width: a hero on a narrow column or in a sheet.
    case bar
    /// One line, for a sticky bar under the title while the page scrolls, or a list of printers.
    case compact
}

public extension StatusHero where Metrics == EmptyView {
    init(state: PrinterStateBadge.State, title: Text, subtitle: Text? = nil, stateLabel: Text? = nil,
         value: Text? = nil, rolling: Double? = nil, progress: Double? = nil, progressTint: Color? = nil,
         timeLeft: Text? = nil, message: Text? = nil, style: Style = .ring, haptics: Bool = true,
         @ViewBuilder actions: () -> Actions) {
        self.init(state: state, title: title, subtitle: subtitle, stateLabel: stateLabel, value: value, rolling: rolling,
                  progress: progress, progressTint: progressTint, timeLeft: timeLeft, message: message, style: style,
                  haptics: haptics, metrics: { EmptyView() }, actions: actions)
    }
}

#if DEBUG
private struct HeroPreview: View {
    let style: StatusHeroLayout

    var body: some View {
        StatusHero(state: .printing, title: Text(verbatim: "tower.3mf"), subtitle: Text(verbatim: "Ender 3 Pro · Layer 84 of 200"),
                   progress: 0.42, timeLeft: Text(verbatim: "1 h 12 min left"), style: style) {
            MetricChip(Text(verbatim: "Nozzle"), value: Text(verbatim: "215"), unit: Text(verbatim: "°C"), systemImage: "flame.fill",
                       tint: .orange)
            MetricChip(Text(verbatim: "Bed"), value: Text(verbatim: "60"), unit: Text(verbatim: "°C"), systemImage: "square.fill",
                       tint: .orange)
        } actions: {
            Button("Pause", systemImage: "pause.fill") {}.actionButton(.primary)
            Button("Cancel", systemImage: "xmark") {}.actionButton(.secondary)
        }
    }
}

#Preview("Status hero", traits: .fixedLayout(width: 393, height: 852)) {
    ScrollView {
        VStack(spacing: Tokens.Spacing.l) {
            ForEach(StatusHeroLayout.allCases, id: \.self) { HeroPreview(style: $0) }
        }
        .padding()
    }
    .background(Backdrop.groupedBackground)
}
#endif
