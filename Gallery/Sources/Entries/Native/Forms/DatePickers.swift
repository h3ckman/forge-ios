// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FormsAndInputEntries {
    static let datePickers = GalleryEntry(
        id: "native.date-pickers", name: "Date and time pickers",
        summary: "Picks a day, a time, or both, within the dates that make sense.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("compact", "Compact"),
            Variant("graphical", "Graphical"),
            Variant("wheel", "Wheel"),
            Variant("range", "Date range limits"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .choice("components", "Shows", ["Date and time", "Date", "Time"]),
                   .toggle("footer", "Explain it", true)],
        rules: [35, 43],
        builtFrom: ["DatePicker", "displayedComponents:", "in: start...", ".datePickerStyle(.compact)",
                    ".datePickerStyle(.graphical)", ".datePickerStyle(.wheel)"],
        usedIn: ["Schedule a print", "Print history filters", "Maintenance reminders"],
        whenToUse: """
            Scheduling and filtering by date: a reminder to start a print tonight, the days a print history \
            covers. Compact is the default in a form row and opens a calendar from the value. Graphical keeps \
            the calendar open when the date is the main thing on the page. Limit the range to the dates that \
            make sense (not in the past for a schedule; from and to that can't cross).
            """,
        whenNotToUse: """
            A duration (a stepper or field in minutes), a relative choice like "In 1 hour" (a menu), or a date \
            that's only shown, never changed (a formatted `Text`). The wheel only when there's room and \
            scrolling through times suits the task.
            """,
        motion: """
            Compact opens its calendar in a popover-like card that grows from the value; months slide as they \
            change and the wheel spins with momentum. With Reduce Motion the card fades in place and months \
            cross-fade.
            """,
        snippet: """
            DatePicker("Start", selection: $start, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
            """,
        stage: .inline(minHeight: 260)
    ) { context in
        DatePickersStage(context: context)
    }
}

private struct DatePickersStage: View {
    let context: EntryContext
    @State private var start = DatePickersStage.date(day: 14, hour: 21, minute: 30)
    @State private var from = DatePickersStage.date(day: 1, hour: 0, minute: 0)
    @State private var to = DatePickersStage.date(day: 14, hour: 0, minute: 0)

    /// The Gallery's "now", fixed so the stage and its snapshots always show the same days.
    private static let now = date(day: 14, hour: 18, minute: 30)
    /// The first day with a print in the sample history.
    private static let historyStart = date(month: 11, day: 1, hour: 0, minute: 0)

    private static func date(month: Int = 12, day: Int, hour: Int, minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)) ?? .now
    }

    private var components: DatePickerComponents {
        switch context.choice("components") {
        case "Date": .date
        case "Time": .hourAndMinute
        default: [.date, .hourAndMinute]
        }
    }

    var body: some View {
        Group {
            switch context.variant {
            case "graphical": schedule(style: .graphical, height: components == .hourAndMinute ? 160 : 480)
            case "wheel": schedule(style: .wheel, height: 300)
            case "range": range
            default: schedule(style: .compact, height: 220)
            }
        }
        .disabled(context.state == .disabled)
    }

    private func schedule(style: Style, height: CGFloat) -> some View {
        Form {
            Section {
                LabeledContent(context.text("Benchy"), value: context.text("Ender 3 Pro"))
                picker(style: style)
            } header: {
                Text(context.text("Schedule a print"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("Thingforge reminds you at this time. The print starts after you check the plate.",
                                      long: "Thingforge sends a reminder at this time, and the print starts only after you've checked that the plate is clear and the filament is loaded."))
                }
            }
        }
        .formsStageHeight(height)
    }

    @ViewBuilder private func picker(style: Style) -> some View {
        let picker = DatePicker(context.text("Start"), selection: $start, in: Self.now..., displayedComponents: components)
            .accessibilityIdentifier(context.id("start"))
        switch style {
        case .compact: picker.datePickerStyle(.compact)
        case .graphical: picker.datePickerStyle(.graphical)
        case .wheel: picker.datePickerStyle(.wheel)
        }
    }

    private var range: some View {
        Form {
            Section {
                DatePicker(context.text("From"), selection: $from, in: Self.historyStart...to, displayedComponents: .date)
                    .accessibilityIdentifier(context.id("from"))
                DatePicker(context.text("To"), selection: $to, in: from...Self.now, displayedComponents: .date)
                    .accessibilityIdentifier(context.id("to"))
            } header: {
                Text(context.text("Print history"))
            } footer: {
                if context.flag("footer") {
                    Text(context.text("Only days with prints can be picked, and From stays before To."))
                }
            }
        }
        .formsStageHeight(220)
    }

    private enum Style { case compact, graphical, wheel }
}
