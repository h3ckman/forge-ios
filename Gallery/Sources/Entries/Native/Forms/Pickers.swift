// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let pickers = GalleryEntry(
        id: "native.pickers", name: "Pickers",
        summary: "Chooses one option from a set, drawn the way the options need.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("segmented", "Segmented"),
            Variant("symbols", "Segmented symbols"),
            Variant("menu", "Menu"),
            Variant("inline", "Inline"),
            Variant("wheel", "Wheel"),
            Variant("palette", "Palette"),
            Variant("navigation", "Navigation link"),
            Variant("tabs", "Tabs"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("footer", "Explain it", true)],
        rules: [20, 19, 42, 43],
        builtFrom: ["Picker", ".pickerStyle(.segmented)", ".pickerStyle(.menu)", ".pickerStyle(.inline)",
                    ".pickerStyle(.wheel)", ".pickerStyle(.palette)", ".paletteSelectionEffect(.symbolVariant(.fill))",
                    ".pickerStyle(.navigationLink)", ".tabsPickerStyle() (ForgeUI, .pickerStyle(.tabs))"],
        usedIn: ["Slicing settings", "Printer setup", "Projects (sort)", "Printer (graphs)", "Edit Filament"],
        whenToUse: """
            Pick the style by kind (rule 20). A few options: a menu in the row, showing the current value. \
            Options that need explaining: a pushed list (navigation link) with a footer under them. Instant \
            switches in content: segmented. A short list that stays visible: inline, also the checkmark group \
            inside a menu. Two to five quick choices heading a menu, often symbols like filament colors: \
            palette. Switching a page's view from its toolbar: tabs. An ordered run people scroll through, \
            with room for it: wheel.
            """,
        whenNotToUse: """
            Actions (a menu of buttons), on or off (a toggle), visual options like infill patterns (picture \
            cards), or more than a dozen options in a menu (push a list instead). Avoid the wheel on iPad and \
            for anything that isn't an ordered run.
            """,
        motion: """
            A menu picker grows from its row and the value cross-fades; segments and tabs slide their pill on a \
            spring; the inline check jumps at once; a pushed list slides in and back after the choice; the wheel \
            spins with momentum. With Reduce Motion menus fade, pushes cross-fade, and pills move without the \
            spring.
            """,
        snippet: """
            Picker("Material", selection: $material) {
                ForEach(materials, id: \\.self) { Text($0) }
            }
            .pickerStyle(.menu)
            """,
        stage: .screen
    ) { context in
        PickersStage(context: context)
    }
}

private struct PickersStage: View {
    enum Graph: Hashable { case nozzle, bed, chamber }
    enum Scope: Hashable { case models, prints }
    enum Sort: Hashable { case added, printed }

    let context: EntryContext
    @State private var graph = Graph.nozzle
    @State private var material = "PLA"
    @State private var preset = "standard"
    @State private var units = "mm"
    @State private var copies = 3
    @State private var filament = Samples.filaments[0].id
    @State private var sort = Sort.added
    @State private var nozzle = 0.4
    @State private var bedShape = "rect"
    @State private var scope = Scope.models
    @State private var grid = true

    private let printer = Samples.printers[0]

    var body: some View {
        NavigationStack {
            Group {
                switch context.variant {
                case "menu": menu
                case "inline": inline
                case "wheel": wheel
                case "palette": standalone(palette)
                case "navigation": navigation
                case "tabs": tabs
                case "symbols": standalone(symbols)
                default: standalone(segmented)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .disabled(context.state == .disabled)
    }

    private var title: String {
        switch context.variant {
        case "menu", "wheel": context.text("Benchy")
        case "inline": context.text("Settings")
        case "palette": context.text("Filament")
        case "symbols", "tabs": context.text("Library")
        default: context.text(printer.name)
        }
    }

    /// A picker that stands alone, on the page at its own size.
    private func standalone(_ content: some View) -> some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity)
                .padding()
        }
        .background(Backdrop.groupedBackground)
    }

    @ViewBuilder private func footer(_ text: String) -> some View {
        if context.flag("footer") { Text(text) }
    }

    // MARK: Segmented: an instant switch in content

    private var segmented: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            Picker(context.text("Graph"), selection: $graph) {
                Text(context.text("Nozzle")).tag(Graph.nozzle)
                Text(context.text("Bed")).tag(Graph.bed)
                Text(context.text("Chamber")).tag(Graph.chamber)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(context.id("graph"))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(printer.name))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(temperature) °C")
                    .font(.largeTitle.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .paced(.forge(), value: graph)
            }
            if context.flag("footer") {
                Text(context.text("The value switches at once; nothing is saved."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 440)
    }

    private var temperature: Int {
        switch graph {
        case .nozzle: printer.nozzle
        case .bed: printer.bed
        case .chamber: 32
        }
    }

    // MARK: Segmented symbols: two views of the same content

    private var symbols: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            HStack {
                Text(context.text("Models"))
                    .font(.headline)
                Spacer()
                Picker(context.text("View As"), selection: $grid) {
                    Image(systemName: "square.grid.2x2")
                        .accessibilityLabel(Text(context.text("Grid")))
                        .tag(true)
                    Image(systemName: "list.bullet")
                        .accessibilityLabel(Text(context.text("List")))
                        .tag(false)
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .accessibilityIdentifier(context.id("view-as"))
            }
            Group {
                if grid {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: Tokens.Spacing.s)], spacing: Tokens.Spacing.s) {
                        ForEach(Samples.models.prefix(6)) { model in
                            IconTile(systemImage: model.systemImage, color: model.color, size: .large)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        ForEach(Samples.models.prefix(3)) { model in
                            Label(context.text(model.name), systemImage: model.systemImage)
                        }
                    }
                }
            }
            .paced(.forge(), value: grid)
            if context.flag("footer") {
                Text(context.text("Symbols alone need a label each for VoiceOver; keep to two or three."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 440)
    }

    // MARK: Menu: a few options in the row

    private var menu: some View {
        Form {
            Section {
                Picker(context.text("Material"), selection: $material) {
                    ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text($0) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("material"))
                Picker(context.text("Preset"), selection: $preset) {
                    Text(context.text("0.12 mm Fine")).tag("fine")
                    Text(context.text("0.20 mm Standard")).tag("standard")
                    Text(context.text("0.28 mm Draft")).tag("draft")
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("preset"))
            } header: {
                Text(context.text("Benchy"))
            } footer: {
                footer(context.text("The row shows the current choice; the menu grows from it."))
            }
        }
    }

    // MARK: Inline: a short list that stays visible

    private var inline: some View {
        Form {
            Section {
                Picker(context.text("Units"), selection: $units) {
                    Text(context.text("Millimeters")).tag("mm")
                    Text(context.text("Inches")).tag("in")
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .accessibilityIdentifier(context.id("units"))
            } header: {
                Text(context.text("Units"))
            } footer: {
                footer(context.text("Thingforge works in millimeters; inches only change what's shown."))
            }
        }
    }

    // MARK: Wheel: an ordered run

    private var wheel: some View {
        Form {
            Section {
                // The wheel draws its rows as they come and doesn't dim them when disabled, so the
                // rows take the disabled controls' gray themselves.
                Picker(context.text("Copies"), selection: $copies) {
                    ForEach(1...20, id: \.self) { count in
                        Text("\(count)")
                            .foregroundStyle(context.state == .disabled ? .tertiary : .primary)
                            .tag(count)
                    }
                }
                .pickerStyle(.wheel)
                .accessibilityIdentifier(context.id("copies"))
            } header: {
                Text(context.text("Copies of Benchy"))
            } footer: {
                footer(context.text("Copies are spread across the plate when you slice."))
            }
        }
    }

    // MARK: Palette: quick choices heading a menu

    private var palette: some View {
        let current = Samples.filaments.first { $0.id == filament } ?? Samples.filaments[0]
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(spacing: Tokens.Spacing.m) {
                Circle()
                    .fill(current.color)
                    .strokeBorder(.separator)
                    .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(current.name)).font(.headline)
                    Text("\(current.material) · \(sort == .added ? context.text("Recently added") : context.text("Recently printed"))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: Tokens.Spacing.s)
                Menu {
                    Picker(context.text("Filament"), selection: $filament) {
                        ForEach(Samples.filaments) { filament in
                            Label(context.text(filament.name), systemImage: "circle")
                                .tint(filament.color)
                                .tag(filament.id)
                        }
                    }
                    .pickerStyle(.palette)
                    .paletteSelectionEffect(.symbolVariant(.fill))
                    Picker(context.text("Sort By"), selection: $sort) {
                        Text(context.text("Added")).tag(Sort.added)
                        Text(context.text("Printed")).tag(Sort.printed)
                    }
                    .pickerStyle(.palette)
                    Section {
                        Button(context.text("Edit Filament"), systemImage: "pencil") {}
                    }
                } label: {
                    Label(context.text("Filament"), systemImage: "circle.lefthalf.filled")
                        .labelStyle(.iconOnly)
                        .frame(width: Tokens.Size.hitTarget * 0.75, height: Tokens.Size.hitTarget * 0.75)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .accessibilityIdentifier(context.id("filament"))
            }
            .padding(Tokens.Spacing.l)
            .background(.background, in: .rect(cornerRadius: Tokens.Radius.l))
            if context.flag("footer") {
                Text(context.text("Each color has its name for VoiceOver; the filled circle marks the choice."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 440)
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
