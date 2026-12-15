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
        builtFrom: ["Label", "LabelStyle", "CapsuleLabelStyle", ".labelStyle(.capsule(_:size:tint:))", "ControlSize",
                    ".glassEffect(.regular, in: .capsule)", ".fill.tertiary"],
        usedIn: ["Printer state badges", "Rows' metadata chips", "Capture badges and coaching", "Overlays on pictures"],
        whenToUse: "A word and a symbol that mark something: a state, a reading, a feature that's on, an instruction over a picture. Pick the fill for where it sits: quiet in rows, tinted for a state, glass over controls, dark glass or a scrim over pictures.",
        whenNotToUse: "Anything you press: a chip you choose is a Toggle in the chip style; an action is a Button. Don't draw another capsule: add a fill or size here instead (rule 49).",
        motion: "None of its own; the icon can carry a symbol effect. A new label replaces the old with the caller's transition.",
        snippet: """
        Label("Printing", systemImage: "printer.fill")
            .labelStyle(.capsule(.tinted(Color(Tokens.Color.Printer.printing))))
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
        ProgressView(value: 0.42) { } currentValueLabel: { Text("42%") }
            .progressViewStyle(.ring)
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        RingStage(context: context)
    }

    static let surface = GalleryEntry(
        id: "kit.surface", name: "Surface",
        summary: "A GroupBox as a solid card on a grouped page.",
        group: .collectionsAndCards, layer: .component, status: .needsReview,
        variants: [Variant("card", "Card"), Variant("label", "With a Label"), Variant("rows", "Rows to the Edges")],
        states: [.full],
        controls: [.textLength],
        rules: [49, 33, 31],
        builtFrom: ["GroupBox", "GroupBoxStyle", "SurfaceGroupBoxStyle", ".groupBoxStyle(.surface)", ".inSurface(padding:)",
                    "Backdrop.groupedSurface"],
        usedIn: ["Gallery: Foundations and About", "Intro cards", "Stat tiles"],
        whenToUse: "A block of content on a grouped page that isn't a list: a stat, an explanation, a demo. Content cards are solid (rule 33).",
        whenNotToUse: "Rows of settings or data: use a List or Form section. Controls over content: use glass.",
        motion: "None of its own.",
        snippet: """
        GroupBox("Nozzle") { … }
            .groupBoxStyle(.surface)
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        SurfaceStage(context: context)
    }

    static let chipToggle = GalleryEntry(
        id: "kit.chip-toggle", name: "Chip Toggle",
        summary: "A Toggle drawn as a glass chip, for filters and one choice among several.",
        group: .formsAndInput, layer: .component, status: .needsReview,
        variants: [Variant("filters", "Filters"), Variant("single", "One Choice")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [49, 30, 42, 43],
        builtFrom: ["Toggle", "ToggleStyle", "ChipToggleStyle", ".toggleStyle(.chip)", ".toggleStyle(.chip(sliding:))",
                    ".toggleTraits(isOn:)", ".glassEffect(.regular.interactive(), in: .capsule)", "matchedGeometryEffect"],
        usedIn: ["Horizontal menu", "Library and Discover filters"],
        whenToUse: "Filters you switch on and off, or one choice among a few shown at once, in a row under a title.",
        whenNotToUse: "Two to four fixed choices that switch the page: a segmented Picker. A setting: a Toggle as a switch.",
        motion: "A filter's highlight fades in; one choice's highlight slides between chips. The words turn the tint and semibold. With Reduce Motion the highlight moves at once.",
        snippet: """
        Toggle("PLA", isOn: $pla).toggleStyle(.chip)
        Toggle("All", isOn: …).toggleStyle(.chip(sliding: namespace))
        """,
        stage: .inline(minHeight: 200)
    ) { context in
        ChipToggleStage(context: context)
    }

    static let buttonStyles = GalleryEntry(
        id: "kit.button-styles", name: "Button Styles",
        summary: "Tiles you see, rows that behave like a list's, and the shutter.",
        group: .formsAndInput, layer: .component, status: .needsReview,
        variants: [Variant("tile", "Tile"), Variant("link-row", "Link Row"), Variant("shutter", "Shutter")],
        states: [.full, .disabled],
        controls: [],
        rules: [49, 20, 43],
        builtFrom: ["Button", "ButtonStyle", "TileButtonStyle", ".buttonStyle(.tile(selected:))", "LinkRowButtonStyle",
                    ".buttonStyle(.linkRow)", "ShutterButtonStyle", ".buttonStyle(.shutter)"],
        usedIn: ["Tune's complexions", "Personal touches' presets and art", "What's New's links", "Capture"],
        whenToUse: "Tile: choices you pick by looking (picture cards, rule 20). Link row: a row in a card that opens something. Shutter: the capture action.",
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
                        .labelStyle(.capsule(.quiet, size: size))
                }
            }
        case "in-use":
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                PrinterStateBadge(.printing, detail: Text(verbatim: "42%"))
                Label(context.text("0.2 mm"), systemImage: "square.3.layers.3d").labelStyle(.capsule(.quiet, size: .mini))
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
                Label(context.text("Quiet"), systemImage: "tag").labelStyle(.capsule(.quiet, size: .small))
                Label(context.text("Tinted"), systemImage: "printer.fill")
                    .labelStyle(.capsule(.tinted(Color(Tokens.Color.Printer.printing)), size: .small))
                Label(context.text("Glass"), systemImage: "drop").labelStyle(.capsule(.glass, size: .small))
                ZStack {
                    Backdrop(.darkPhoto).frame(height: 96).clipShape(.rect(cornerRadius: Tokens.Radius.m))
                    HStack(spacing: Tokens.Spacing.s) {
                        Label(context.text("Dark glass"), systemImage: "camera").labelStyle(.capsule(.darkGlass, size: .small))
                        Label(context.text("Scrim"), systemImage: "text.bubble").labelStyle(.capsule(.scrim(), size: .small))
                    }
                }
            }
        }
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
            ProgressView(value: value) { } currentValueLabel: { percent }
                .progressViewStyle(.ring(track: false))
                .frame(width: 140, height: 140)
        case "sizes":
            HStack(spacing: Tokens.Spacing.xl) {
                ForEach([60.0, 100, 160], id: \.self) { side in
                    ProgressRing(value: value)
                        .frame(width: side, height: side)
                }
            }
        default:
            Group {
                if context.state == .loading {
                    ProgressView()
                } else {
                    ProgressView(value: value) { } currentValueLabel: { percent }
                }
            }
            .progressViewStyle(.ring)
            .frame(width: 140, height: 140)
        }
    }
}

private struct SurfaceStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "label":
            GroupBox {
                Text(context.text("The nozzle is at 215 °C.", long: "The nozzle reached its target of 215 °C and holds it within a degree."))
            } label: {
                Label(context.text("Nozzle"), systemImage: "flame.fill")
            }
            .groupBoxStyle(.surface)
        case "rows":
            VStack(spacing: 0) {
                ForEach(["Ender 3 Pro", "Voron 2.4", "Prusa MK4"], id: \.self) { name in
                    LabeledContent(context.text(name), value: context.text("Ready"))
                        .padding(Tokens.Spacing.l)
                    if name != "Prusa MK4" { Divider().padding(.leading, Tokens.Spacing.l) }
                }
            }
            .inSurface(padding: 0)
        default:
            Text(context.text("A block of content on a grouped page.", long: "A block of content on a grouped page: a stat, an explanation, a demo, solid rather than glass."))
                .inSurface()
        }
    }
}

private struct ChipToggleStage: View {
    let context: EntryContext
    @State private var filters: Set<String> = ["PLA"]
    @State private var choice = "All"
    @Namespace private var chips

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            if context.variant == "single" {
                ForEach(["All", "Models", "Prints"], id: \.self) { name in
                    Toggle(context.text(name), isOn: Binding(get: { choice == name }, set: { if $0 { choice = name } }))
                        .toggleStyle(.chip(sliding: chips))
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

    var body: some View {
        switch context.variant {
        case "link-row":
            VStack(spacing: 0) {
                Button { } label: { Label("Learn More About Printers", systemImage: "book") }
                    .buttonStyle(.linkRow)
                Divider().padding(.leading, Tokens.Spacing.l)
                Button { } label: { Label("Open the Guide", systemImage: "arrow.up.forward.app") }
                    .buttonStyle(.linkRow)
            }
            .inSurface(padding: 0)
            .disabled(context.state == .disabled)
            .frame(maxWidth: 420)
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
                    .accessibilityAddTraits(chosen == index ? .isSelected : [])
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
