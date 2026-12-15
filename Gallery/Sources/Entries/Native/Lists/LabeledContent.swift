// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension ListsAndRowsEntries {
    static let labeledContent = GalleryEntry(
        id: "native.labeled-content", name: "Labeled content and values",
        summary: "A label and its value, lined up and formatted the iOS way.",
        group: .listsAndRows, layer: .native,
        variants: [Variant("values", "Text Values"), Variant("formatted", "Formatted Values"), Variant("custom", "Custom Content"),
                   Variant("subtitles", "With a Second Line"), Variant("copyable", "Copyable")],
        states: [.full, .loading, .error],
        controls: [.textLength],
        rules: [10, 22, 35, 42, 44],
        builtFrom: ["LabeledContent(_:value:)", "LabeledContent(_:value:format:)", "LabeledContent(content:label:)",
                    ".textSelection(.enabled)", ".contextMenu", "Gauge", ".redacted(reason: .placeholder)"],
        usedIn: ["Printer details", "Model details", "Slice summary", "About"],
        whenToUse: "Read-only facts in a list or form: a printer's temperatures, a slice's weight and time, a model's license. Pass a format style and the value is formatted for the person's locale. Make values people copy (an address, a version) selectable.",
        whenNotToUse: "Not for something you can change (use the control itself in the row), and not for long text; give that its own section.",
        motion: "None of its own: a changed value swaps in place. Numbers can count with a numeric content transition; with Reduce Motion they swap.",
        snippet: """
        LabeledContent("Nozzle", value: nozzle,
                       format: .measurement(width: .abbreviated, usage: .asProvided))
        """,
        stage: .screen
    ) { context in
        LabeledContentStage(context: context)
    }
}

private struct LabeledContentStage: View {
    let context: EntryContext
    @State private var retrying = false
    @State private var copied: String?

    private var printer: Samples.Printer { Samples.printers[0] }
    private var model: Samples.Model { Samples.models[1] }
    private var known: Bool { context.state != .error || retrying }

    var body: some View {
        NavigationStack {
            Form {
                if context.state == .error, !retrying { failure }
                switch context.variant {
                case "formatted": formatted
                case "custom": custom
                case "subtitles": subtitles
                case "copyable": copyable
                default: values
                }
            }
            .redacted(reason: context.state == .loading || retrying ? .placeholder : [])
            .navigationTitle(context.text(printer.name))
            .navigationBarTitleDisplayMode(.inline)
            .task(id: retrying) {
                guard retrying else { return }
                try? await Task.sleep(for: .seconds(1.2))
                retrying = false
            }
        }
    }

    /// What happened, and Retry (rule 22). The labels stay; unknown values read "Unknown".
    private var failure: some View {
        Section {
            Label(context.text("Couldn't reach Ender 3 Pro", long: "Couldn't reach Ender 3 Pro on your network"),
                  systemImage: "wifi.exclamationmark")
            Button(context.text("Retry")) { retrying = true }
                .accessibilityIdentifier(context.id("retry"))
        } footer: {
            Text(context.text("Showing what Thingforge knew last."))
        }
    }

    private func value(_ text: String) -> String { known ? text : "—" }

    @ViewBuilder private var values: some View {
        Section(context.text("Printer")) {
            LabeledContent(context.text("Name"), value: context.text(printer.name))
            LabeledContent(context.text("Model"), value: context.text(printer.model))
            LabeledContent(context.text("Connector"), value: context.text(printer.connector))
            LabeledContent(context.text("Firmware"), value: value("Klipper"))
        }
        Section(context.text("Now")) {
            LabeledContent(context.text("Status"), value: value(ListSamples.state(printer, context)))
            LabeledContent(context.text("Nozzle"), value: value(ListSamples.celsius(printer.nozzle)))
            LabeledContent(context.text("Bed"), value: value(ListSamples.celsius(printer.bed)))
        }
    }

    /// Values handed over with their format style, so they read right in every locale.
    @ViewBuilder private var formatted: some View {
        Section {
            if known {
                LabeledContent(context.text("Nozzle"), value: Measurement(value: 215, unit: UnitTemperature.celsius),
                               format: .measurement(width: .abbreviated, usage: .asProvided))
                LabeledContent(context.text("Filament"), value: Measurement(value: Double(model.grams), unit: UnitMass.grams),
                               format: .measurement(width: .abbreviated, usage: .asProvided))
                LabeledContent(context.text("Print time"), value: Duration.seconds(model.minutes * 60),
                               format: .units(allowed: [.hours, .minutes], width: .abbreviated))
                LabeledContent(context.text("Done"), value: printer.progress, format: .percent.precision(.fractionLength(0)))
                LabeledContent(context.text("Filament cost"), value: 0.62, format: .currency(code: "EUR"))
            } else {
                ForEach(["Nozzle", "Filament", "Print time", "Done", "Filament cost"], id: \.self) { label in
                    LabeledContent(context.text(label), value: "—")
                }
            }
            LabeledContent(context.text("Sliced"), value: Self.sliced, format: .dateTime.day().month().hour().minute())
        } header: {
            Text(context.text(model.name))
        } footer: {
            Text(context.text("Each value is formatted for the language and region on this iPhone."))
        }
    }

    private static let sliced = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 14, minute: 5)) ?? .now

    /// Content that isn't a string: a status with its word, a swatch, a gauge.
    @ViewBuilder private var custom: some View {
        Section {
            LabeledContent(context.text("Status")) {
                HStack(spacing: Tokens.Spacing.xs) {
                    Circle()
                        .fill(Color(Tokens.Color.Printer.printing))
                        .frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
                        .accessibilityHidden(true)
                    Text(value(ListSamples.state(printer, context)))
                }
            }
            LabeledContent(context.text("Filament")) {
                HStack(spacing: Tokens.Spacing.xs) {
                    Circle()
                        .fill(Samples.filaments[0].color)
                        .overlay(Circle().strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
                        .frame(width: Tokens.Size.statusDot * 1.6, height: Tokens.Size.statusDot * 1.6)
                        .accessibilityHidden(true)
                    Text(context.text(Samples.filaments[0].name))
                }
            }
            LabeledContent(context.text("Spool")) {
                Gauge(value: known ? Samples.filaments[0].remaining : 0) {
                    Text(context.text("Spool"))
                } currentValueLabel: {
                    Text(known ? Samples.filaments[0].remaining.formatted(.percent.precision(.fractionLength(0))) : "—")
                }
                .gaugeStyle(.linearCapacity)
                .frame(maxWidth: Tokens.Size.inspectorWidth / 2)
                .accessibilityIdentifier(context.id("spool"))
            }
            LabeledContent(context.text("Next")) {
                Label(context.text("Benchy"), systemImage: "sailboat.fill")
                    .labelStyle(.titleAndIcon)
            }
        } footer: {
            Text(context.text("The status says its state in words as well as color."))
        }
    }

    /// A label with a line under it that explains the value.
    @ViewBuilder private var subtitles: some View {
        Section(context.text("Slice")) {
            LabeledContent {
                Text(value("0.2 mm"))
            } label: {
                Text(context.text("Layer height"))
                Text(context.text("Thinner layers look smoother and take longer."))
            }
            LabeledContent {
                Text(value("15 %"))
            } label: {
                Text(context.text("Infill"))
                Text(context.text("How solid the inside is."))
            }
            LabeledContent {
                Text(value(context.text("Tree")))
            } label: {
                Text(context.text("Supports"))
                Text(context.text("Hold up the parts that hang over nothing.",
                                  long: "Hold up the parts of the model that hang over nothing while they print."))
            }
        }
    }

    /// Values people copy into a browser or a bug report: selectable, with Copy in the menu.
    @ViewBuilder private var copyable: some View {
        Section {
            copyRow(context.text("Address"), "ender.local:7125")
            copyRow(context.text("Moonraker"), "v0.9.3-42")
            copyRow(context.text("Klipper"), "v0.12.0-118")
            copyRow(context.text("Serial"), "TF-SAMPLE-0042")
        } header: {
            Text(context.text("About this printer"))
        } footer: {
            if let copied {
                Text(context.text("Copied \(copied)."))
            } else {
                Text(context.text("Touch and hold a value to copy it."))
            }
        }
    }

    private func copyRow(_ label: String, _ text: String) -> some View {
        LabeledContent(label) {
            Text(verbatim: value(text))
                .monospaced()
                .textSelection(.enabled)
        }
        .contextMenu {
            Button(context.text("Copy"), systemImage: "doc.on.doc") {
                UIPasteboard.general.string = text
                copied = label
            }
        }
        .accessibilityIdentifier(context.id("copy.\(text)"))
    }
}
