// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let listPickers = GalleryEntry(
        id: "native.list-pickers", name: "Pickers in lists",
        summary: "A setting's choice in its row: a menu, a pushed list, checkmarks or picture cards.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("menu", "Menu rows"),
            Variant("navigation", "Pushed lists"),
            Variant("inline", "Checkmark sections"),
            Variant("cards", "Picture cards"),
        ],
        states: [.full, .loading, .disabled],
        controls: [.textLength, .toggle("footer", "Explain it", true)],
        rules: [20, 22, 25, 42, 43],
        builtFrom: ["Form", "Section(content:header:footer:)", "Picker", ".pickerStyle(.menu)",
                    ".pickerStyle(.navigationLink)", ".pickerStyle(.inline)", "Label(title:icon:) with a subtitle",
                    "Button", ".accessibilityAddTraits(.isSelected)", "LazyVGrid", ".redacted(reason: .placeholder)"],
        usedIn: ["Slicing settings", "Printer setup", "Edit Filament", "Plate (material)"],
        whenToUse: """
            Pick the row's style by what the options need (rule 20). A few short options: a menu in the row, \
            its value trailing. Options that need a sentence each: a pushed list, a subtitle under each option \
            and a footer under them. A handful that should stay visible: checkmark rows in their own section. \
            Options people judge by eye, like materials or infill: picture cards, built from plain buttons, \
            each with a name and a word on what it's for.
            """,
        whenNotToUse: """
            On or off (a toggle), a number (a stepper or a field), or more than a dozen options in a menu \
            (push a list, with search past thirty).
            """,
        motion: """
            The menu grows from its row and the value cross-fades; the pushed list slides in and back after the \
            choice; checkmarks jump at once; a picture card's ring moves on a short spring. With Reduce Motion \
            menus fade, pushes cross-fade, and the ring moves at once.
            """,
        snippet: """
            Picker("Seam", selection: $seam) {
                Section {
                    ForEach(Seam.allCases) { seam in
                        Label { Text(seam.name); Text(seam.detail) } icon: { Image(systemName: seam.symbol) }
                            .tag(seam)
                    }
                } footer: { Text("Where each layer starts and ends.") }
            }
            .pickerStyle(.navigationLink)
            """,
        stage: .inline(minHeight: 420)
    ) { context in
        ListPickersStage(context: context)
    }
}

private struct ListPickersStage: View {
    enum Seam: String, CaseIterable, Identifiable {
        case aligned = "Aligned", nearest = "Nearest", back = "Back", random = "Random"
        var id: String { rawValue }

        var systemImage: String {
            switch self {
            case .aligned: "line.3.horizontal"
            case .nearest: "point.topleft.down.to.point.bottomright.curvepath"
            case .back: "arrow.up.to.line"
            case .random: "shuffle"
            }
        }

        var detail: String {
            switch self {
            case .aligned: "One neat line up the side; easy to sand."
            case .nearest: "The shortest travel; the seam wanders."
            case .back: "Hidden at the back of the plate."
            case .random: "Scattered dots, no line; slower."
            }
        }
    }

    let context: EntryContext
    @State private var printer = Samples.printers[0].id
    @State private var material = "PLA"
    @State private var preset = "standard"
    @State private var seam = Seam.aligned
    @State private var nozzle = 0.4
    @State private var support = "none"
    @State private var adhesion = "skirt"
    @State private var filament = Samples.filaments[0].id

    private var loading: Bool { context.state == .loading }

    var body: some View {
        Group {
            switch context.variant {
            case "navigation": navigation
            case "inline": inline
            case "cards": cards
            default: menus
            }
        }
        .disabled(context.state != .full)
        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
        .frame(maxWidth: 520)
    }

    @ViewBuilder private func footer(_ text: String) -> some View {
        if context.flag("footer") { Text(context.text(text)) }
    }

    // MARK: Menu rows

    private var menus: some View {
        Form {
            Section {
                Picker(selection: $printer) {
                    ForEach(Samples.printers) { printer in
                        Text(context.text(printer.name)).tag(printer.id)
                    }
                } label: {
                    Label(context.text("Printer"), systemImage: "printer")
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("printer"))
                Picker(selection: $material) {
                    ForEach(["PLA", "PETG", "TPU", "ASA"], id: \.self) { Text($0).tag($0) }
                } label: {
                    Label(context.text("Material"), systemImage: "circle.lefthalf.filled")
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("material"))
                Picker(selection: $preset) {
                    Section(context.text("Thingforge")) {
                        Text(context.text("0.12 mm Fine")).tag("fine")
                        Text(context.text("0.20 mm Standard")).tag("standard")
                        Text(context.text("0.28 mm Draft")).tag("draft")
                    }
                    Section(context.text("Yours")) {
                        Text(context.text("Voron PETG fast")).tag("voron-fast")
                    }
                } label: {
                    Label(context.text("Preset"), systemImage: "slider.horizontal.3")
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("preset"))
            } header: {
                Text(context.text("Benchy"))
            } footer: {
                footer(loading ? "Reading the printer's profiles…" : "A few short options: a menu in the row, the value trailing.")
            }
            .redacted(reason: loading ? .placeholder : [])
        }
        .formsStageHeight(320)
    }

    // MARK: Pushed lists, each option explained

    private var navigation: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(selection: $seam) {
                        Section {
                            ForEach(Seam.allCases) { seam in
                                Label {
                                    Text(context.text(seam.rawValue))
                                    Text(context.text(seam.detail))
                                } icon: {
                                    Image(systemName: seam.systemImage)
                                }
                                .tag(seam)
                            }
                        } footer: {
                            Text(context.text("Where each layer starts and ends leaves a small mark. Choose where it goes."))
                        }
                    } label: {
                        Label(context.text("Seam"), systemImage: "line.diagonal")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier(context.id("seam"))
                    Picker(selection: $nozzle) {
                        Section {
                            ForEach([0.2, 0.4, 0.6, 0.8], id: \.self) { size in
                                Label {
                                    Text("\(size, format: .number.precision(.fractionLength(1))) mm")
                                    Text(context.text(nozzleDetail(size)))
                                } icon: {
                                    Image(systemName: "circle.circle")
                                }
                                .tag(size)
                            }
                        } footer: {
                            Text(context.text("Match the nozzle fitted to the printer."))
                        }
                    } label: {
                        Label(context.text("Nozzle"), systemImage: "circle.circle")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier(context.id("nozzle"))
                } footer: {
                    footer(loading ? "Reading the printer's profiles…" : "Each option is explained on the page it opens.")
                }
                .redacted(reason: loading ? .placeholder : [])
            }
            .navigationTitle(context.text("Quality"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .formsStageHeight(320)
    }

    private func nozzleDetail(_ size: Double) -> String {
        switch size {
        case 0.2: "Fine detail, slow."
        case 0.4: "The usual size."
        case 0.6: "Faster, stronger walls."
        default: "Fastest; visible lines."
        }
    }

    // MARK: Checkmark sections

    private var inline: some View {
        Form {
            Section {
                Picker(context.text("Supports"), selection: $support) {
                    Label(context.text("None"), systemImage: "nosign").tag("none")
                    Label(context.text("Tree"), systemImage: "tree").tag("tree")
                    Label(context.text("Grid"), systemImage: "square.grid.3x3").tag("grid")
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .accessibilityIdentifier(context.id("support"))
            } header: {
                Text(context.text("Supports"))
            } footer: {
                footer("Tree supports touch the model in fewer places and peel off cleaner.")
            }
            Section {
                Picker(context.text("Bed adhesion"), selection: $adhesion) {
                    Text(context.text("Skirt")).tag("skirt")
                    Text(context.text("Brim")).tag("brim")
                    Text(context.text("Raft")).tag("raft")
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .accessibilityIdentifier(context.id("adhesion"))
            } header: {
                Text(context.text("Bed adhesion"))
            } footer: {
                footer("A brim helps tall, thin parts and materials that lift at the corners.")
            }
        }
        .redacted(reason: loading ? .placeholder : [])
        .formsStageHeight(420)
    }

    // MARK: Picture cards

    private var cards: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            Text(context.text("Filament"))
                .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                ForEach(Samples.filaments) { filament in
                    MaterialCard(context: context, filament: filament, selected: self.filament == filament.id) {
                        self.filament = filament.id
                    }
                }
            }
            .redacted(reason: loading ? .placeholder : [])
            if context.flag("footer") {
                Text(context.text("Each card names its material and what it's good for, so color is never the only cue."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedBackground)
    }
}

/// One filament as a picture card: a plain button whose label is the swatch, the name, the
/// material and its temperatures, with a ring and a check when chosen.
private struct MaterialCard: View {
    let context: EntryContext
    let filament: Samples.Filament
    let selected: Bool
    let choose: () -> Void
    @Environment(\.forgeMotion) private var motion

    private var use: String {
        switch filament.material {
        case "PETG": "Tough, a little flexible"
        case "TPU": "Bends and grips"
        case "ASA": "Outdoors, in the sun"
        default: "Easy, sharp detail"
        }
    }

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(alignment: .top) {
                    Circle()
                        .fill(filament.color.gradient)
                        .strokeBorder(.separator)
                        .frame(width: Tokens.Size.thumbnail * 0.8, height: Tokens.Size.thumbnail * 0.8)
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                        .contentTransition(.symbolEffect(.replace))
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(filament.name))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(context.text("\(filament.material) · \(use)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(filament.nozzle) °C · \(filament.bed) °C")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.Radius.l)
                    .strokeBorder(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: selected ? 2 : 1)
            }
            .contentShape(.rect(cornerRadius: Tokens.Radius.l))
        }
        .buttonStyle(.plain)
        .animation(motion.resolve(.forge()), value: selected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(context.id("card-\(filament.id)"))
    }
}
