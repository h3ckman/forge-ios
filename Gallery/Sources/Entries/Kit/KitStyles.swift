// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The kit's shared styles (ForgeUI `Kit/Styles/`): iOS's own controls with a look of ours,
// each through its style protocol (rule 49). One entry per family, every style a variant.

extension KitEntries {
    static let capsuleLabel = GalleryEntry(
        id: "kit.capsule-label", name: "Capsule Label",
        summary: "A Label in a capsule: badges, chips, marks, readings and instructions.",
        group: .statusAndData, layer: .component, status: .needsReview,
        variants: [Variant("fills", "Fills"), Variant("sizes", "Sizes"), Variant("in-use", "In Use"),
                   Variant("over-pictures", "Over Pictures")],
        states: [.full],
        controls: [.textLength],
        rules: [49, 32, 33, 42, 45],
        builtFrom: ["Label", "LabelStyle", "CapsuleLabelStyle", ".labelStyle(.capsule(_:))", ".controlSize(_:)", ".tint(_:)",
                    ".glassEffect(.regular, in: .capsule)", ".fill.tertiary"],
        usedIn: ["Printer state badges", "Rows' metadata chips", "Capture badges and coaching", "Overlays on pictures"],
        whenToUse: "A word and a symbol that mark something: a state, a reading, a feature that's on, an instruction over a picture. Pick the fill for where it sits: quiet in rows, tinted for a state, glass over controls, dark glass or a scrim over pictures.",
        whenNotToUse: "Anything you press: a chip you choose is a Toggle in the chip style; an action is a Button. Don't draw another capsule: add a fill or size here instead (rule 49).",
        motion: "None of its own; the icon can carry a symbol effect. A new label replaces the old with the caller's transition.",
        snippet: """
        Label("Printing", systemImage: "printer.fill")
            .labelStyle(.capsule(.accent))
            .tint(Color(Tokens.Color.Printer.printing))
            .controlSize(.small)
        Label("Macro", systemImage: "camera.macro").labelStyle(.captureBadge(.on))
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        CapsuleLabelStage(context: context)
    }

    static let ring = GalleryEntry(
        id: "kit.ring", name: "Ring",
        summary: "A ProgressView or Gauge drawn as a ring around its value.",
        group: .statusAndData, layer: .component, status: .needsReview,
        variants: [Variant("progress", "Progress"), Variant("gauge", "Gauge"), Variant("no-track", "Without a Track"),
                   Variant("sizes", "Sizes")],
        states: [.full, .loading],
        controls: [.count("value", "Value (%)", 0...100, initial: 42)],
        rules: [49, 38, 39, 42],
        builtFrom: ["ProgressView(value:)", "Gauge(value:in:)", "RingProgressViewStyle", "RingGaugeStyle",
                    ".progressViewStyle(.ring)", ".gaugeStyle(.ring)", "Circle().trim(from:to:)"],
        usedIn: ["Status hero", "Live values", "The shutter's series", "Capture countdown"],
        whenToUse: "A single fraction worth a glance: a print's progress, a countdown, a series being taken. The value goes in the current-value label, in the middle.",
        whenNotToUse: "Several values to compare (use a chart or metric chips) or a value with no end (use iOS's spinner: an indeterminate ProgressView in the ring style is one).",
        motion: "The ring eases to a new value at the slow duration token, at the motion speed; with Reduce Motion it lands at once.",
        snippet: """
        ProgressView(value: 0.42) { Text("Printing") } currentValueLabel: { Text("42%") }
            .progressViewStyle(.ring)
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        RingStage(context: context)
    }

    static let card = GalleryEntry(
        id: "kit.card", name: "Card",
        summary: "Apple's two containers as cards: a GroupBox that shows something, a link or button that opens it.",
        group: .collectionsAndCards, layer: .component, status: .needsReview,
        variants: [Variant("shows", "Shows Something"), Variant("opens", "Opens Something"), Variant("rows", "Rows to the Edges"),
                   Variant("border", "Border"), Variant("shadow", "Shadow"), Variant("border-shadow", "Border and Shadow"),
                   Variant("selecting", "Selecting")],
        states: [.full, .loading, .disabled, .error],
        controls: [.textLength],
        rules: [50, 49, 33, 42, 47],
        builtFrom: ["GroupBox", ".groupBoxStyle(.card)", "NavigationLink", "Button", ".buttonStyle(.card)", ".cardEdge(_:)",
                    ".cardSize(_:)", ".backgroundStyle(_:)", ".redacted(reason: .placeholder)", ".disabled(_:)"],
        usedIn: ["Gallery: Browse, Foundations and About", "Card kinds", "Intro cards", "Stat tiles"],
        whenToUse: "A block of content on a page that isn't a list: a GroupBox when it only shows something, a link or button when it opens something. Content cards are solid (rule 33).",
        whenNotToUse: "Rows of settings or data: use a List or Form section. Controls over content: use glass.",
        motion: "A card that opens something shrinks a little while pressed and zooms into its page.",
        snippet: """
        GroupBox("Nozzle") { … }
            .groupBoxStyle(.card)

        NavigationLink(value: model) { ModelCard(…) }
            .buttonStyle(.card)

        Grid { … }
            .cardEdge(.border)
        """,
        stage: .inline(minHeight: 300)
    ) { context in
        CardStage(context: context)
    }

    static let chipToggle = GalleryEntry(
        id: "kit.chip-toggle", name: "Chip Toggle",
        summary: "A Toggle drawn as a glass chip, for filters and one choice among several.",
        group: .formsAndInput, layer: .component, status: .needsReview,
        variants: [Variant("filters", "Filters"), Variant("single", "One Choice")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [49, 30, 42, 43],
        builtFrom: ["Toggle", "ToggleStyle", "ChipToggleStyle", ".toggleStyle(.chip)", "HorizontalMenu(selection:)", ".toggleStyle(.chip(sliding:))",
                    ".toggleTraits(isOn:)", ".glassEffect(.regular.interactive(), in: .capsule)", "matchedGeometryEffect"],
        usedIn: ["Horizontal menu", "Library and Discover filters"],
        whenToUse: "Filters you switch on and off, in a row under a title. One choice among a few is a selection, not toggles: `HorizontalMenu(selection:)`, which draws its chips in this style with a sliding highlight.",
        whenNotToUse: "Two to four fixed choices that switch the page: a segmented Picker. A setting: a Toggle as a switch.",
        motion: "A filter's highlight fades in; one choice's highlight slides between chips. The words turn semibold and stay primary. With Reduce Motion the highlight moves at once.",
        snippet: """
        Toggle("PLA", isOn: $pla).toggleStyle(.chip)
        HorizontalMenu(selection: $kind) {
            Text("Models").tag(Kind.models)
            Text("Prints").tag(Kind.prints)
        }
        """,
        stage: .inline(minHeight: 200)
    ) { context in
        ChipToggleStage(context: context)
    }

    static let buttonStyles = GalleryEntry(
        id: "kit.button-styles", name: "Button Styles",
        summary: "Tiles you see, swatches and symbols to pick, rows that behave like a list's, and the shutter.",
        group: .formsAndInput, layer: .component, status: .needsReview,
        variants: [Variant("tile", "Tile"), Variant("swatch", "Swatch"), Variant("glyph", "Glyph"),
                   Variant("link-row", "Link Row"), Variant("shutter", "Shutter")],
        states: [.full, .disabled],
        controls: [],
        rules: [49, 20, 43],
        builtFrom: ["Button", "ButtonStyle", "TileButtonStyle", ".buttonStyle(.tile(selected:))", "SwatchButtonStyle",
                    ".buttonStyle(.swatch(_:selected:))", "GlyphButtonStyle", ".buttonStyle(.glyph(fill:selected:))",
                    "LinkRowButtonStyle", ".buttonStyle(.linkRow)", "RowsCard", ".labeledContentStyle(.cardRow)",
                    "ShutterButtonStyle", ".buttonStyle(.shutter)"],
        usedIn: ["Personal touches' presets, art, colors and symbols", "Filament colors",
                 "What's New's links", "Capture"],
        whenToUse: "Tile: choices you pick by looking (picture cards, rule 20). Swatch and glyph: a curated grid of colors or symbols. Link row: a row in a card that opens something, a button or link around a LabeledContent in .linkRow inside a RowsCard; the style adds the chevron, or the arrow out for Safari (.linkRow(.web)). Shutter: the capture action.",
        whenNotToUse: "Actions with words: iOS's own .bordered, .borderedProminent, .glass and .glassProminent styles, through the kit's actionButton.",
        motion: "Pressed, each dims or shrinks a little; a chosen tile shows its ring and check at once.",
        snippet: """
        Button { pick(preset) } label: { PresetArt(preset) }
            .buttonStyle(.tile(selected: preset == chosen))
        """,
        stage: .inline(minHeight: 240)
    ) { context in
        ButtonStylesStage(context: context)
    }

    static let hudToggle = GalleryEntry(
        id: "kit.hud-toggle", name: "HUD Toggle",
        summary: "Flash, grid and units over a camera, as iOS's own glass toggle.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("native", "iOS's Glass Toggle")],
        states: [.full, .disabled],
        controls: [],
        rules: [49, 48, 30, 43],
        builtFrom: ["Toggle", "GlassToggleStyle", ".toggleStyle(.glass)", ".toggleStyle(.button)", ".buttonStyle(.glass(_:))", "Glass.tint(_:)",
                    ".buttonBorderShape(.circle)", ".symbolVariant(.fill)", ".sensoryFeedback(.selection, trigger:)"],
        usedIn: ["Capture's HUD", "The live camera"],
        whenToUse: "A setting you switch on and off over a picture, shown as its symbol: flash, grid, units. iOS draws it selected while it's on.",
        whenNotToUse: "Over content that isn't a picture: a toggle in a form, or a toolbar button.",
        motion: "The symbol swaps to its filled form (replace) and the glass takes the tint while it's on, with the selection haptic; the glass is iOS's own.",
        snippet: "Toggle(\"Flash\", systemImage: \"bolt\", isOn: $flash).toggleStyle(.glass)",
        stage: .inline(minHeight: 220), backdrop: .cameraFeed
    ) { context in
        HUDToggleStage(context: context)
    }

    static let stepsProgress = GalleryEntry(
        id: "kit.steps-progress", name: "Steps Progress",
        summary: "A ProgressView as one capsule per step, for a welcome or a setup wizard.",
        group: .statusAndData, layer: .component, status: .needsReview,
        variants: [Variant("standard", "Standard"), Variant("many", "Many Steps")],
        states: [.full],
        controls: [.count("step", "Step", 1...8, initial: 2)],
        rules: [49, 38],
        builtFrom: ["ProgressView(value:total:)", "ProgressViewStyle", "StepsProgressViewStyle", ".progressViewStyle(.steps(_:))"],
        usedIn: ["The welcome pager", "Printer setup"],
        whenToUse: "A flow of a few known steps, to show where you are and how many are left.",
        whenNotToUse: "Progress with no fixed steps: a bar or a ring. More than about eight steps: say \"Step 3 of 12\" instead.",
        motion: "The next capsule fills in the tint at the flow's own pace; with Reduce Motion at once.",
        snippet: "ProgressView(value: 2, total: 5) { Text(\"Setup\") } currentValueLabel: { Text(\"2 of 5\") }.progressViewStyle(.steps(5))",
        stage: .inline(minHeight: 140)
    ) { context in
        let total = context.variant == "many" ? 8 : 5
        let step = min(context.count("step"), total)
        ProgressView(value: Double(step), total: Double(total)) { Text("Setup") } currentValueLabel: {
            Text("\(step) of \(total)")
        }
        .progressViewStyle(.steps(total))
        .frame(maxWidth: 360)
    }

    static let metricValues = GalleryEntry(
        id: "kit.metric-values", name: "Metric Values",
        summary: "LabeledContent drawn as a metric chip, or as a big figure under its label.",
        group: .statusAndData, layer: .component, status: .needsReview,
        variants: [Variant("chips", "Chips"), Variant("figures", "Figures")],
        states: [.full],
        controls: [.textLength],
        rules: [49, 38, 44],
        builtFrom: ["LabeledContent", "LabeledContentStyle", "MetricChipLabeledContentStyle", ".labeledContentStyle(.metricChip)",
                    "MetricLabeledContentStyle", ".labeledContentStyle(.metric)"],
        usedIn: ["Metric chips", "The status hero", "Slice results", "Siri cards"],
        whenToUse: "Chips: a few live readings in a row (nozzle, bed, speed). Figures: the two or three numbers a card leads with (time, grams, layers).",
        whenNotToUse: "A value with its own row in a list: plain LabeledContent. A value to compare over time: a chart.",
        motion: "Values roll in place with numericText; the style adds none.",
        snippet: """
        LabeledContent("Nozzle") { Text("215 °C") }.labeledContentStyle(.metricChip)
        LabeledContent("Time") { Text("1 h 12 min") }.labeledContentStyle(.metric)
        """,
        stage: .inline(minHeight: 160)
    ) { context in
        LabeledContentStylesStage(context: context)
    }

    static let glassControlGroup = GalleryEntry(
        id: "kit.glass-control-group", name: "Glass Control Group",
        summary: "A ControlGroup as one glass capsule of symbol buttons.",
        group: .glassAndOverlays, layer: .component, status: .needsReview,
        variants: [Variant("horizontal", "Horizontal"), Variant("vertical", "Vertical")],
        states: [.full, .disabled],
        controls: [],
        rules: [49, 33, 43],
        builtFrom: ["ControlGroup", "ControlGroupStyle", "GlassControlGroupStyle", ".controlGroupStyle(.glass)",
                    ".glassEffect(.regular.interactive(), in: .capsule)"],
        usedIn: ["Plate tools", "Media controls"],
        whenToUse: "Two to four related actions floating over a canvas or a picture: undo and redo, zoom in and out.",
        whenNotToUse: "Actions in a bar: put them in the toolbar, where iOS groups them. A choice: a segmented Picker.",
        motion: "Interactive glass: it lifts and glows under a finger, as iOS draws it.",
        snippet: """
        ControlGroup {
            Button("Undo", systemImage: "arrow.uturn.backward") { … }
            Button("Redo", systemImage: "arrow.uturn.forward") { … }
        }
        .controlGroupStyle(.glass)
        """,
        stage: .inline(minHeight: 200), backdrop: .plate
    ) { context in
        GlassControlGroupStage(context: context)
    }
}

// MARK: - Stages

private struct CapsuleLabelStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "sizes":
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                ForEach([ControlSize.mini, .small, .regular, .large], id: \.self) { size in
                    Label(context.text("PLA · 215 °C", long: "PLA at 215 °C, bed 60 °C"), systemImage: "flame.fill")
                        .labelStyle(.capsule(.quiet))
                        .controlSize(size)
                }
            }
        case "in-use":
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                PrinterStateBadge(.printing, detail: Text(verbatim: "42%"))
                Label(context.text("0.2 mm"), systemImage: "square.3.layers.3d").labelStyle(.capsule(.quiet)).controlSize(.mini)
                Label(context.text("Macro"), systemImage: "camera.macro").labelStyle(.captureBadge(.on))
                    .padding(Tokens.Spacing.s).background(.black, in: .rect(cornerRadius: Tokens.Radius.m))
            }
        case "over-pictures":
            ZStack {
                Backdrop(.photo).frame(height: 220).clipShape(.rect(cornerRadius: Tokens.Radius.l))
                VStack(spacing: Tokens.Spacing.m) {
                    Label(context.text("Hold steady"), systemImage: "hand.raised").labelStyle(.overlayCapsule)
                    Label(context.text("Move closer", long: "Move closer to the part"), systemImage: "arrow.down.forward.and.arrow.up.backward")
                        .labelStyle(.coaching(.guide))
                }
            }
        default:
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                Label(context.text("Quiet"), systemImage: "tag").labelStyle(.capsule(.quiet))
                Label(context.text("Tinted"), systemImage: "printer.fill")
                    .labelStyle(.capsule(.accent))
                    .tint(Color(Tokens.Color.Printer.printing))
                Label(context.text("Glass"), systemImage: "drop").labelStyle(.capsule(.glass))
                ZStack {
                    Backdrop(.darkPhoto).frame(height: 96).clipShape(.rect(cornerRadius: Tokens.Radius.m))
                    HStack(spacing: Tokens.Spacing.s) {
                        Label(context.text("Dark glass"), systemImage: "camera").labelStyle(.capsule(.darkGlass))
                        Label(context.text("Scrim"), systemImage: "text.bubble").labelStyle(.capsule(.scrim()))
                    }
                }
            }
            .controlSize(.small)
        }
    }
}

/// The metrics sit side by side, and stack at the accessibility text sizes, where three in a
/// row would truncate (rule 44).
private struct LabeledContentStylesStage: View {
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if context.variant == "figures" {
            layout(spacing: Tokens.Spacing.xl) {
                LabeledContent { Text(verbatim: "1 h 12 min") } label: { Text(context.text("Time")) }
                LabeledContent { Text(verbatim: "38 g") } label: { Text(context.text("Filament", long: "Filament used")) }
                LabeledContent { Text(verbatim: "214") } label: { Text(context.text("Layers")) }
            }
            .labeledContentStyle(.metric)
        } else {
            layout(spacing: Tokens.Spacing.s) {
                LabeledContent { Text(verbatim: "215 °C") } label: { Label(context.text("Nozzle"), systemImage: "flame") }
                LabeledContent { Text(verbatim: "60 °C") } label: { Label(context.text("Bed"), systemImage: "square.fill") }
                LabeledContent { Text(verbatim: "100%") } label: { Label(context.text("Speed", long: "Print speed"), systemImage: "speedometer") }
            }
            .font(.subheadline)
            .labeledContentStyle(.metricChip)
        }
    }

    private func layout<Content: View>(spacing: Double, @ViewBuilder content: () -> Content) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
        return layout(content)
    }
}

private struct RingStage: View {
    let context: EntryContext

    private var value: Double { Double(context.count("value")) / 100 }

    var body: some View {
        let percent = Text(value, format: .percent.precision(.fractionLength(0))).font(.title2.bold())
        switch context.variant {
        case "gauge":
            Gauge(value: value * 10, in: 0...10) { Text("Timer") } currentValueLabel: {
                Text(Int((1 - value) * 10), format: .number).font(.largeTitle.bold())
            }
            .gaugeStyle(.ring)
            .frame(width: 140, height: 140)
        case "no-track":
            ProgressView(value: value) { Text("Printing") } currentValueLabel: { percent }
                .progressViewStyle(.ring(track: false))
                .frame(width: 140, height: 140)
        case "sizes":
            HStack(spacing: Tokens.Spacing.xl) {
                ForEach([60.0, 100, 160], id: \.self) { side in
                    ProgressView(value: value) { Text("Printing") }
                        .progressViewStyle(.ring)
                        .frame(width: side, height: side)
                }
            }
        default:
            Group {
                if context.state == .loading {
                    ProgressView { Text("Printing") }
                } else {
                    ProgressView(value: value) { Text("Printing") } currentValueLabel: { percent }
                }
            }
            .progressViewStyle(.ring)
            .frame(width: 140, height: 140)
        }
    }
}

private struct CardStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "opens":
                opens
            case "rows":
                rows
            case "border", "shadow", "border-shadow":
                HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                    shows
                    opens
                }
                .cardEdge(context.variant == "border" ? .border : context.variant == "shadow" ? .shadow : .borderAndShadow)
            case "selecting":
                HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                    opens.selectionMark(isSelecting: true, isSelected: true)
                    opens.selectionMark(isSelecting: true, isSelected: false)
                }
            default:
                shows
            }
        }
        .cardState(state)
        .frame(maxWidth: 420)
    }

    private var state: CardState {
        switch context.state {
        case .loading: .loading
        case .disabled: .disabled
        case .error: .error
        default: .normal
        }
    }

    private var shows: some View {
        GroupBox {
            Text(context.text("The nozzle is at 215 °C.", long: "The nozzle reached its target of 215 °C and holds it within a degree."))
        } label: {
            Label(context.text("Nozzle"), systemImage: "flame.fill")
        }
        .groupBoxStyle(.card)
    }

    private var opens: some View {
        Button {} label: {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Rectangle().fill(Color.orange.gradient)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .overlay { Image(systemName: "cube.fill").font(.largeTitle).foregroundStyle(.white) }
                    .clipShape(ConcentricRectangle())
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Benchy")).font(.headline)
                    Text(context.text("Printables", long: "From Printables, by CreativeTools")).font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, Tokens.Spacing.xs)
            }
            .padding(Tokens.Spacing.s)
        }
        .buttonStyle(.card)
    }

    private var rows: some View {
        RowsCard {
            ForEach(["Ender 3 Pro", "Voron 2.4", "Prusa MK4"], id: \.self) { name in
                LabeledContent(context.text(name), value: context.text("Ready"))
            }
        }
    }
}

private struct ChipToggleStage: View {
    let context: EntryContext
    @State private var filters: Set<String> = ["PLA"]
    @State private var choice = "All"

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            if context.variant == "single" {
                HorizontalMenu(selection: $choice) {
                    ForEach(["All", "Models", "Prints"], id: \.self) { name in
                        Text(context.text(name)).tag(name)
                    }
                }
            } else {
                ForEach(["PLA", "PETG", "TPU"], id: \.self) { name in
                    Toggle(context.text(name), isOn: Binding(get: { filters.contains(name) },
                                                             set: { if $0 { filters.insert(name) } else { filters.remove(name) } }))
                        .toggleStyle(.chip)
                }
            }
        }
        .paced(value: choice)
        .disabled(context.state == .disabled)
    }
}

private struct ButtonStylesStage: View {
    let context: EntryContext
    @State private var chosen = 1

    private let swatches: [(name: String, color: Color)] = [("Ember", .orange), ("Steel", .gray), ("Moss", .green),
                                                            ("Sky", .blue), ("Plum", .purple)]
    private let glyphs: [(name: String, symbol: String)] = [("Printer", "printer.fill"), ("Cube", "cube.fill"),
                                                            ("Bolt", "bolt.fill"), ("Star", "star.fill"), ("Leaf", "leaf.fill")]

    var body: some View {
        switch context.variant {
        case "link-row":
            RowsCard(Text(context.text("Learn More"))) {
                Button { } label: {
                    LabeledContent { EmptyView() } label: { Label(context.text("Learn More About Printers"), systemImage: "book") }
                }
                Button { } label: {
                    LabeledContent { EmptyView() } label: { Label(context.text("Open the Guide"), systemImage: "arrow.up.forward.app") }
                }
            }
            .buttonStyle(.linkRow)
            .disabled(context.state == .disabled)
            .frame(maxWidth: 420)
        case "swatch":
            HStack(spacing: Tokens.Spacing.s) {
                ForEach(Array(swatches.enumerated()), id: \.offset) { index, swatch in
                    Button(context.text(swatch.name)) { chosen = index }
                        .buttonStyle(.swatch(swatch.color, selected: chosen == index))
                }
            }
            .disabled(context.state == .disabled)
        case "glyph":
            HStack(spacing: Tokens.Spacing.s) {
                ForEach(Array(glyphs.enumerated()), id: \.offset) { index, glyph in
                    Button { chosen = index } label: { Label(context.text(glyph.name), systemImage: glyph.symbol) }
                        .buttonStyle(.glyph(fill: Color(Tokens.Color.Data.all[1]), selected: chosen == index))
                }
            }
            .disabled(context.state == .disabled)
        case "shutter":
            Button("Take Photo") { }
                .buttonStyle(.shutter)
                .padding(Tokens.Spacing.l)
                .background(.black, in: .rect(cornerRadius: Tokens.Radius.l))
                .disabled(context.state == .disabled)
        default:
            HStack(spacing: Tokens.Spacing.m) {
                ForEach(0..<3, id: \.self) { index in
                    Button { chosen = index } label: {
                        RoundedRectangle(cornerRadius: Tokens.Radius.m)
                            .fill(Color(Tokens.Color.Data.all[index]).gradient)
                            .frame(width: 88, height: 88)
                    }
                    .buttonStyle(.tile(selected: chosen == index))
                    .accessibilityLabel(Text("Look \(index + 1)"))
                }
            }
            .disabled(context.state == .disabled)
        }
    }
}

private struct GlassControlGroupStage: View {
    let context: EntryContext

    var body: some View {
        ControlGroup {
            Button("Undo", systemImage: "arrow.uturn.backward") { }
            Button("Redo", systemImage: "arrow.uturn.forward") { }
            Button("Fit", systemImage: "arrow.up.left.and.arrow.down.right") { }
        }
        .controlGroupStyle(.glass(axis: context.variant == "vertical" ? .vertical : .horizontal))
        .disabled(context.state == .disabled)
    }
}

/// iOS's own button toggle in glass, over the camera.
private struct HUDToggleStage: View {
    let context: EntryContext
    @State private var flash = true
    @State private var grid = false
    @State private var units = true

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) { toggles }
            .toggleStyle(.glass)
            .environment(\.colorScheme, .dark)
            .disabled(context.state == .disabled)
    }

    @ViewBuilder private var toggles: some View {
        Toggle("Flash", systemImage: flash ? "bolt.fill" : "bolt", isOn: $flash)
        Toggle("Grid", systemImage: grid ? "grid.circle.fill" : "grid", isOn: $grid)
        Toggle("Millimeters", systemImage: "ruler", isOn: $units)
    }
}
