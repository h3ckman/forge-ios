// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Each kind of kit card filled with Gallery sample data, so the card entries, shelves and the
/// collection browser show the same cards. Each comes at the size given (`cardSize(_:)`); model,
/// printer, editorial and media are content for a card link or button (`opening(_:)`).
@MainActor
enum SampleCards {
    enum Kind: String, CaseIterable {
        case model = "Model", printer = "Printer", editorial = "Editorial", media = "Media"
    }

    static func model(_ model: Samples.Model, _ context: EntryContext, size: CardSize = .regular,
                      longName: Bool = false) -> some View {
        ModelCard(title: Text(longName ? context.text(model.name, long: Self.longName(model)) : context.text(model.name)),
                  source: Text(context.text(model.author, long: "\(model.author) · \(model.license)")),
                  fit: (Samples.fit(model), printer: Text(context.text(Samples.fitPrinter))),
                  marks: size == .compact ? [] : [CardMark(id: "license", title: Text(verbatim: model.license), systemImage: "c.circle")]) {
            CollectionArt.ModelThumbnail(model: model)
        }
        .cardSize(size)
    }

    private static func longName(_ model: Samples.Model) -> String {
        "\(model.name), remixed with a longer name than any card expects"
    }

    static func printer(_ printer: Samples.Printer, _ context: EntryContext, size: CardSize = .regular) -> some View {
        let state = PrinterStateBadge.State(rawValue: printer.state.rawValue) ?? .idle
        let running = printer.state == .printing || printer.state == .paused
        return PrinterCard(name: Text(context.text(printer.name)),
                           detail: Text(context.text("\(printer.model) · \(printer.connector)")),
                           state: state,
                           progress: running ? printer.progress : nil,
                           job: printer.job.map { Text(verbatim: $0) },
                           timeLeft: printer.minutesLeft.map { Text(context.text("\(minutes($0)) left")) },
                           isLive: printer.state != .offline) {
            CollectionArt.CameraStill(color: printer.color, progress: running ? printer.progress : 0,
                                      offline: printer.state == .offline)
        }
        .cardSize(size)
    }

    static func editorial(_ story: Samples.EditorialStory, _ context: EntryContext, size: CardSize = .large) -> some View {
        EditorialCard(eyebrow: Text(context.text(story.eyebrow)), headline: Text(context.text(story.headline)),
                      summary: Text(context.text(story.summary))) {
            CollectionArt.StoryArt(story: story)
        }
        .cardSize(size)
    }

    static func media(_ model: Samples.Model, _ context: EntryContext, size: CardSize = .regular,
                      play: (() -> Void)? = {}) -> some View {
        let seconds = Samples.timelapseSeconds(model)
        return MediaCard(title: Text(context.text("\(model.name) timelapse")),
                         subtitle: Text(context.text("Ender 3 Pro · \(context.date(model.added))")),
                         duration: Text(Duration.seconds(seconds), format: .time(pattern: .minuteSecond)),
                         play: play) {
            CollectionArt.CameraStill(color: model.color, progress: 0.9)
        }
        .cardSize(size)
    }

    /// A kind shown on its own as a card that opens something, as an app puts it in a link or
    /// button (`.buttonStyle(.card)`).
    static func opening(_ card: some View) -> some View {
        Button {} label: { card }
            .buttonStyle(.card)
    }

    static func card(_ kind: Kind, index: Int, _ context: EntryContext, size: CardSize, longName: Bool = false) -> some View {
        Group {
            switch kind {
            case .model:
                model(Samples.models[index % Samples.models.count], context, size: size, longName: longName)
            case .printer:
                printer(context.printers.isEmpty ? Samples.printers[0] : context.printers[index % context.printers.count], context,
                        size: size)
            case .editorial:
                editorial(Samples.editorialStories[index % Samples.editorialStories.count], context,
                          size: size)
            case .media:
                media(Samples.models[index % Samples.models.count], context, size: size)
            }
        }
    }

    static func stat(_ context: EntryContext) -> some View {
        let grams = Samples.gramsPerDay.map(\.grams).reduce(0, +)
        return StatCard(title: Text(context.text("Filament this week")), systemImage: "scalemass.fill", color: .orange,
                        value: Text(context.number(Double(grams))), unit: Text(verbatim: "g"),
                        trend: StatTrend(.up, words: Text(context.text("32% more than last week"))),
                        bars: Samples.gramsPerDay.map { (label: context.text($0.day), value: Double($0.grams)) },
                        footer: Text(context.text("Updated 2 min ago")))
    }

    static func rows(_ printer: Samples.Printer, _ context: EntryContext) -> some View {
        RowsCard(Text(context.text("Temperatures")), systemImage: "thermometer.medium", color: .orange) {
            LabeledContent {
                Text(context.temperature(Double(printer.nozzle)))
            } label: {
                Label { Text(context.text("Nozzle")) } icon: {
                    Image(systemName: "flame.fill").foregroundStyle(HeatScale.color(at: Double(printer.nozzle) / 215))
                }
            }
            LabeledContent {
                Text(context.temperature(Double(printer.bed)))
            } label: {
                Label { Text(context.text("Bed")) } icon: {
                    Image(systemName: "square.3.layers.3d.bottom.filled").foregroundStyle(HeatScale.color(at: Double(printer.bed) / 60))
                }
            }
            LabeledContent {
                Text(context.temperature(31))
            } label: {
                Label { Text(context.text("Chamber")) } icon: {
                    Image(systemName: "cube.transparent").foregroundStyle(HeatScale.color(at: 0.3))
                }
            }
            Button {} label: {
                LabeledContent {
                    Text(0.6, format: .percent)
                } label: {
                    Label { Text(context.text("Part fan")) } icon: { Image(systemName: "fan.fill").foregroundStyle(.teal) }
                }
                .labeledContentStyle(.cardLinkRow)
            }
            .buttonStyle(.plain)
        }
    }

    static func summary(_ context: EntryContext) -> some View {
        SummaryCard(Text(context.text("Slice summary")), subtitle: Text(context.text("Benchy · 0.2 mm · PLA")),
                    systemImage: "square.stack.3d.up.fill", color: .purple) {
            SliceSummary(.init(printTime: .seconds(3_120), filamentGrams: 14.2, filamentMeters: 4.7, layers: 240,
                               slicer: "OrcaSlicer", slicerVersion: "2.5.3"))
        } actions: {
            Button(context.text("Print…"), systemImage: "printer") {}.actionButton(.primary)
            Button(context.text("Save G-code"), systemImage: "square.and.arrow.down") {}.actionButton(.secondary)
        }
    }

    static func minutes(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

extension CardSize {
    /// The width a single card of this size is shown at on an inline stage.
    var stageWidth: CGFloat {
        switch self {
        case .compact: 150
        case .regular: 210
        case .large: 330
        case .wide, .fullBleed: 440
        }
    }

    /// The size named by a Size control's option.
    init(choice: String) {
        switch choice {
        case "Compact": self = .compact
        case "Large": self = .large
        case "Wide": self = .wide
        case "Full Bleed": self = .fullBleed
        default: self = .regular
        }
    }

    static let choices = ["Compact", "Regular", "Large", "Wide", "Full Bleed"]
}
