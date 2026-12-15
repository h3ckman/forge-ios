// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let toolbarPickers = GalleryEntry(
        id: "native.toolbar-pickers", name: "Toolbar pickers",
        summary: "A page's current choice, shown and changed from its toolbar.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("menu", "Menu with checkmarks"),
            Variant("picker", "Picker as a menu"),
            Variant("segmented", "Segmented in the middle"),
            Variant("title", "Title menu"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("value", "Show the value in the button", true)],
        rules: [19, 20, 43],
        builtFrom: ["ToolbarItem(placement: .primaryAction)", "Menu", "Picker in a Menu", ".pickerStyle(.inline)",
                    "Picker in a toolbar", ".pickerStyle(.menu)", "ToolbarItem(placement: .principal)",
                    ".pickerStyle(.segmented)", ".toolbarTitleMenu", ".disabled(_:)"],
        usedIn: ["Printer (which printer)", "Printer (graph range)", "Projects (scope)", "Slicing (plate)"],
        whenToUse: """
            A choice that changes what the whole page shows: which printer, which time range, models or prints. \
            A menu button carries the current value and checks it inside; a Picker in the toolbar draws that \
            for you. Two or three views of the same page sit in the middle as a segmented control. When the \
            page is about one of several things, the title itself opens the menu.
            """,
        whenNotToUse: """
            Settings that belong to one row (a picker in the form), choices that need explaining (a pushed \
            list), or actions, which are buttons. Don't fill the bar: one picker per toolbar.
            """,
        motion: """
            The menu grows out of its toolbar button and the button's value cross-fades; the segment's pill \
            slides on a spring; the title menu grows down from the title. With Reduce Motion they fade.
            """,
        snippet: """
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Picker("Range", selection: $range) {
                        ForEach(Range.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
            }
            """,
        stage: .inline(minHeight: 380)
    ) { context in
        ToolbarPickersStage(context: context)
            .id("\(context.variant).\(context.state.rawValue)")
    }
}

private struct ToolbarPickersStage: View {
    enum Range: String, CaseIterable, Identifiable {
        case hour = "1 h", six = "6 h", day = "24 h", week = "7 d"
        var id: String { rawValue }
    }

    enum Scope: String, CaseIterable, Identifiable {
        case models = "Models", prints = "Prints", printers = "Printers"
        var id: String { rawValue }
    }

    let context: EntryContext
    @State private var printerID = Samples.printers[0].id
    @State private var range = Range.six
    @State private var scope = Scope.models

    private var printer: Samples.Printer { Samples.printers.first { $0.id == printerID } ?? Samples.printers[0] }

    var body: some View {
        NavigationStack {
            page
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
                .modifier(TitleMenu(active: context.variant == "title") { printerPicker })
        }
        .disabled(context.state == .disabled)
        .formsStageHeight(380)
        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
        .frame(maxWidth: 520)
    }

    // MARK: The page under the bar

    @ViewBuilder private var page: some View {
        switch context.variant {
        case "picker":
            List {
                Section {
                    ForEach(readings, id: \.label) { reading in
                        LabeledContent(reading.label) {
                            Text(reading.value).monospacedDigit()
                        }
                    }
                } header: {
                    Text(context.text("Last \(range.rawValue)"))
                } footer: {
                    Text(context.text("The range applies to every graph on this page."))
                }
            }
            .navigationTitle(context.text("Temperatures"))
        case "segmented":
            List {
                switch scope {
                case .models:
                    ForEach(Samples.models.prefix(4)) { model in
                        Label(context.text(model.name), systemImage: model.systemImage)
                    }
                case .prints:
                    ForEach(Samples.prints.prefix(4)) { print in
                        Label(context.text("\(print.model) · \(print.printer)"),
                              systemImage: print.outcome == .done ? "checkmark.circle" : "xmark.circle")
                    }
                case .printers:
                    ForEach(Samples.printers.prefix(4)) { printer in
                        Label(context.text(printer.name), systemImage: printer.systemImage)
                    }
                }
            }
            .paced(value: scope)
        default:
            List {
                Section {
                    LabeledContent(context.text("State"), value: context.text(printer.state.rawValue.capitalized))
                    LabeledContent(context.text("Nozzle"), value: "\(printer.nozzle) °C")
                    LabeledContent(context.text("Bed"), value: "\(printer.bed) °C")
                    LabeledContent(context.text("Connection"), value: printer.connector)
                } header: {
                    Text(context.text(printer.model))
                }
            }
            .navigationTitle(context.text(printer.name))
            .navigationSubtitle(context.variant == "title" ? context.text("Tap the title to switch printers") : "")
        }
    }

    private var readings: [(label: String, value: String)] {
        let span = switch range {
        case .hour: 1
        case .six: 3
        case .day: 6
        case .week: 9
        }
        return [
            (context.text("Nozzle, highest"), "\(printer.nozzle + span) °C"),
            (context.text("Bed, highest"), "\(printer.bed + span / 3) °C"),
            (context.text("Chamber, average"), "\(28 + span) °C"),
        ]
    }

    // MARK: The toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        switch context.variant {
        case "picker":
            ToolbarItem(placement: .primaryAction) {
                Picker(context.text("Range"), selection: $range) {
                    ForEach(Range.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("range"))
            }
        case "segmented":
            ToolbarItem(placement: .principal) {
                Picker(context.text("Show"), selection: $scope) {
                    ForEach(Scope.allCases) { Text(context.text($0.rawValue)).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .accessibilityIdentifier(context.id("scope"))
            }
        case "title":
            ToolbarItem(placement: .primaryAction) {
                Button(context.text("Camera"), systemImage: "video") {}
            }
        default:
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    printerPicker
                    Section {
                        Button(context.text("Add Printer"), systemImage: "plus") {}
                    }
                } label: {
                    if context.flag("value") {
                        Label {
                            Text(context.text(printer.name))
                        } icon: {
                            Image(systemName: "printer")
                        }
                        .labelStyle(.titleAndIcon)
                    } else {
                        Label(context.text("Printer"), systemImage: "printer")
                    }
                }
                .accessibilityIdentifier(context.id("printer-menu"))
            }
        }
    }

    /// The printers as checkmarks, each with its state on a second line.
    private var printerPicker: some View {
        Picker(context.text("Printer"), selection: $printerID) {
            ForEach(Samples.printers) { printer in
                Label {
                    Text(context.text(printer.name))
                    Text(context.text(printer.state.rawValue.capitalized))
                } icon: {
                    Image(systemName: printer.state == .offline ? "wifi.slash" : printer.systemImage)
                }
                .tag(printer.id)
            }
        }
        .pickerStyle(.inline)
    }
}

/// Puts the menu on the navigation title, for the variant that uses one.
private struct TitleMenu<Items: View>: ViewModifier {
    let active: Bool
    @ViewBuilder let items: Items

    func body(content: Content) -> some View {
        if active {
            content.toolbarTitleMenu { items }
        } else {
            content
        }
    }
}
