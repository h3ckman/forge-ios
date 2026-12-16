// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlanceEntries {
    static let standBy = GalleryEntry(
        id: "native.standby", name: "StandBy and the Smart Stack",
        summary: "The print across the room, on an iPhone charging on its side.",
        group: .glance, layer: .native,
        variants: [
            Variant("large", "Full screen"),
            Variant("stack", "Smart Stack"),
            Variant("night", "At night"),
        ],
        states: [.full, .loading, .empty, .error],
        controls: [.textLength, .choice("phase", "Print", GlanceSamplePrint.Phase.allCases.map(\.rawValue)),
                   .count("progress", "Progress %", 0...100, initial: 42)],
        rules: [22, 36, 41, 42],
        builtFrom: [".supportedFamilies([.systemSmall])", ".containerBackground(for: .widget)",
                    "@Environment(\\.widgetRenderingMode)", ".widgetAccentable()", "TimelineEntryRelevance",
                    "ActivityConfiguration (StandBy)"],
        usedIn: ["StandBy", "Smart Stack", "Home Screen"],
        whenToUse: """
            Reading the print from across the room: the percent and time left large, the state in a word and \
            a symbol. StandBy draws small widgets bigger, without their background, so give the system the \
            background with containerBackground. Two Smart Stacks sit side by side; relevance puts the print \
            on top while it runs. At night everything turns red and dim: hierarchy comes from size and \
            opacity, never color.
            """,
        whenNotToUse: """
            Detail people read up close (lists of files, settings), anything to type, or a bright background \
            that would light a dark bedroom.
            """,
        motion: """
            Widgets cross-fade to a new entry and numbers roll; swiping a Smart Stack moves to the next widget. \
            With Reduce Motion they fade.
            """,
        snippet: """
            PrintWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
            // In the timeline provider: on top of the stack while a print runs.
            TimelineEntry(date: .now, relevance: TimelineEntryRelevance(score: printing ? 100 : 0))
            """,
        stage: .inline(minHeight: 260), backdrop: .plain
    ) { context in
        StandByStage(context: context)
            .id("\(context.variant).\(context.state.rawValue)")
    }
}

private struct StandByStage: View {
    let context: EntryContext

    var body: some View {
        let print = GlanceSamplePrint(context: context)
        Group {
            switch context.variant {
            case "stack": StandByStacks(context: context, print: print)
            case "night":
                StandByPrint(context: context, print: print)
                    .grayscale(1)
                    .colorMultiply(Color(red: 1, green: 0.2, blue: 0.15))
                    .opacity(0.85)
            default: StandByPrint(context: context, print: print)
            }
        }
        .padding(Tokens.Spacing.xl)
        .frame(maxWidth: 600)
        .aspectRatio(2, contentMode: .fit)
        .background(.black, in: .rect(cornerRadius: Tokens.Radius.xl))
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(context.id("standby"))
    }
}

/// The empty and offline states, large enough to read across the room (rule 22).
private struct StandByMessage: View {
    let context: EntryContext
    let systemImage: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(context.text(title))
                .font(.title2.bold())
                .lineLimit(2)
            Text(context.text(detail))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// One widget drawn full screen: a large ring on the left, the print in big type on the right.
private struct StandByPrint: View {
    let context: EntryContext
    let print: GlanceSamplePrint

    var body: some View {
        switch context.state {
        case .empty:
            StandByMessage(context: context, systemImage: "printer", title: "No printer",
                           detail: "Add a printer in Thingforge to follow its prints here.")
        case .error:
            StandByMessage(context: context, systemImage: "wifi.slash", title: "\(print.printer.name) is offline",
                           detail: "Last seen 12 min ago at \(print.percentText).")
        default:
            HStack(spacing: Tokens.Spacing.xl) {
                ZStack {
                    ProgressView(value: print.progress)
                        .progressViewStyle(.glanceRing(lineWidth: Tokens.Spacing.m))
                        .tint(Color(print.phase.color))
                    VStack(spacing: 0) {
                        Image(systemName: print.phase.systemImage)
                            .font(.title2)
                            .foregroundStyle(Color(print.phase.color))
                        Text(print.percentText)
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: print.progress))
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Label(context.text(print.phase.rawValue), systemImage: print.phase.systemImage)
                        .font(.headline)
                        .foregroundStyle(Color(print.phase.color))
                    Text(context.text(print.job))
                        .font(.title.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(context.text(print.timeLeftText))
                        .font(.title3)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Label(context.text("\(print.printer.name) · \(print.nozzleText)"), systemImage: "flame.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .redacted(reason: context.state == .loading ? .placeholder : [])
        }
    }
}

/// Two Smart Stacks side by side: the printers on the left, and a stack on the right that a tap
/// moves between the print and the last print, with dots for where it is.
private struct StandByStacks: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    @Environment(\.forgeMotion) private var motion
    @State private var page = 0

    var body: some View {
        HStack(spacing: Tokens.Spacing.xl) {
            printers
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            HStack(spacing: Tokens.Spacing.s) {
                Button {
                    page = (page + 1) % 2
                } label: {
                    Group {
                        if page == 0 { current } else { lastPrint }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(.rect)
                    .transition(.opacity)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(context.text("Shows the next widget in the stack")))
                .accessibilityIdentifier(context.id("stack"))
                VStack(spacing: Tokens.Spacing.xs) {
                    ForEach(0..<2, id: \.self) { index in
                        Circle()
                            .fill(index == page ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.3)))
                            .frame(width: Tokens.Spacing.xs + 1, height: Tokens.Spacing.xs + 1)
                    }
                }
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(motion.resolve(.forge()), value: page)
    }

    @ViewBuilder private var printers: some View {
        switch context.state {
        case .empty:
            StandByMessage(context: context, systemImage: "printer", title: "No printers",
                           detail: "Add one in Thingforge.")
        default:
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(context.text("Printers"))
                    .font(.headline)
                    .foregroundStyle(.secondary)
                ForEach(Samples.printers.prefix(3)) { printer in
                    let state: Samples.Printer.State = context.state == .error && printer.id == print.printer.id ? .offline : printer.state
                    HStack(spacing: Tokens.Spacing.s) {
                        Image(systemName: GlanceStatus.symbol(state))
                            .foregroundStyle(Color(GlanceStatus.color(state)))
                            .frame(width: Tokens.Spacing.xl)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(context.text(printer.name))
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Text(context.text(GlanceStatus.word(state, printer: printer)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .redacted(reason: context.state == .loading ? .placeholder : [])
        }
    }

    @ViewBuilder private var current: some View {
        switch context.state {
        case .empty:
            StandByMessage(context: context, systemImage: "cube", title: "Nothing printing",
                           detail: "Prints you start show here.")
        case .error:
            StandByMessage(context: context, systemImage: "wifi.slash", title: "Offline",
                           detail: "\(print.printer.name) · seen 12 min ago")
        default:
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Label(context.text(print.phase.rawValue), systemImage: print.phase.systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(print.phase.color))
                Spacer(minLength: 0)
                Text(print.percentText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                Text(context.text(print.job))
                    .font(.headline)
                    .lineLimit(1)
                ProgressView(value: print.progress)
                Text(context.text(print.timeLeftText))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .redacted(reason: context.state == .loading ? .placeholder : [])
        }
    }

    private var lastPrint: some View {
        let last = Samples.prints[0]
        return VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Label(context.text("Last print"), systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(Tokens.Color.Printer.done))
            Spacer(minLength: 0)
            Text(context.text(last.model))
                .font(.title2.bold())
                .lineLimit(1)
            Text(context.text("\(last.minutes) min · \(last.printer)"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .redacted(reason: context.state == .loading ? .placeholder : [])
    }
}
