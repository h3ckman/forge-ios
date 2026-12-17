// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let pushedPickers = GalleryEntry(
        id: "native.pickers-pushed", name: "Pickers That Push",
        summary: "Pickers that need a page's stack: a list pushed to explain its options, and tabs in the bar.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("navigation", "Navigation link"),
            Variant("tabs", "Tabs"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("footer", "Explain it", true)],
        rules: [20, 19, 42, 43],
        builtFrom: ["Picker", ".pickerStyle(.navigationLink)", ".tabsPickerStyle() (ForgeUI, .pickerStyle(.tabs))",
                    "NavigationStack", ".toolbar"],
        usedIn: ["Printer setup", "Library"],
        whenToUse: """
            Options that need explaining: a navigation link pushes a list, with a footer under the options. \
            Switching a page's view from its toolbar: tabs. Both need the page's own stack and bar, so they run \
            whole screen here; the other picker styles are on Pickers.
            """,
        whenNotToUse: """
            A few options that need no explaining (a menu in the row), or switching content inside the page \
            (segmented).
            """,
        motion: """
            A pushed list slides in and back after the choice; tabs slide their pill on a spring. With Reduce \
            Motion pushes cross-fade and the pill moves without the spring.
            """,
        snippet: """
            Picker("Nozzle", selection: $nozzle) {
                ForEach(sizes, id: \\.self) { Text("\\($0) mm") }
            }
            .pickerStyle(.navigationLink)
            """,
        stage: .screen,
        added: "2026-12-17", changed: "2026-12-17"
    ) { context in
        PushedPickersStage(context: context)
    }
}

private struct PushedPickersStage: View {
    enum Scope: Hashable { case models, prints }

    let context: EntryContext
    @State private var nozzle = 0.4
    @State private var bedShape = "rect"
    @State private var scope = Scope.models

    private let printer = Samples.printers[0]

    var body: some View {
        NavigationStack {
            Group {
                switch context.variant {
                case "tabs": tabs
                default: navigation
                }
            }
            .navigationTitle(context.variant == "tabs" ? context.text("Library") : context.text(printer.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .disabled(context.state == .disabled)
    }

    @ViewBuilder private func footer(_ text: String) -> some View {
        if context.flag("footer") { Text(text) }
    }

    // MARK: Navigation link: options that need explaining

    private var navigation: some View {
        Form {
            Section {
                Picker(context.text("Nozzle"), selection: $nozzle) {
                    Section {
                        ForEach([0.2, 0.4, 0.6, 0.8], id: \.self) { size in
                            Text("\(size, format: .number.precision(.fractionLength(1))) mm").tag(size)
                        }
                    } footer: {
                        Text(context.text("Match the nozzle on the printer. 0.4 mm is the usual size; bigger prints faster with thicker lines."))
                    }
                }
                .pickerStyle(.navigationLink)
                .accessibilityIdentifier(context.id("nozzle"))
                Picker(context.text("Bed shape"), selection: $bedShape) {
                    Section {
                        Text(context.text("Rectangle")).tag("rect")
                        Text(context.text("Circle")).tag("circle")
                    } footer: {
                        Text(context.text("Delta printers have round beds; most others are rectangles."))
                    }
                }
                .pickerStyle(.navigationLink)
                .accessibilityIdentifier(context.id("bed-shape"))
            } footer: {
                footer(context.text("Each option is explained on the page it opens."))
            }
        }
    }

    // MARK: Tabs: a page's views from its toolbar

    private var tabs: some View {
        List {
            if scope == .models {
                ForEach(Samples.models.prefix(4)) { model in
                    Label {
                        Text(context.text(model.name))
                        Text("\(model.material) · \(model.minutes) min")
                    } icon: {
                        Image(systemName: model.systemImage)
                    }
                }
            } else {
                ForEach(Samples.prints.prefix(4)) { print in
                    Label {
                        Text(context.text(print.model))
                        Text(context.text(print.printer))
                    } icon: {
                        Image(systemName: print.outcome == .done ? "checkmark.circle" : "xmark.circle")
                    }
                }
            }
        }
        .paced(value: scope)
    }

    /// The tabs variant switches the page's views from the middle of its bar.
    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if context.variant == "tabs" {
            ToolbarItem(placement: .principal) {
                Picker(context.text("Show"), selection: $scope) {
                    Text(context.text("Models")).tag(Scope.models)
                    Text(context.text("Prints")).tag(Scope.prints)
                }
                .tabsPickerStyle()
                .accessibilityIdentifier(context.id("scope"))
            }
        }
    }
}
