// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The kit's status and input pieces: the printer state badge, the slice summary, the code
// block, action buttons, the hold-to-confirm button and number entry.

extension KitEntries {
    static let printerStateBadge = GalleryEntry(
        id: "kit.printer-state-badge", name: "Printer State Badge",
        summary: "A printer's state as a tinted capsule: a symbol, a word and a detail.",
        group: .statusAndData, layer: .component,
        variants: [Variant("all", "Every State"), Variant("detail", "With Detail"), Variant("custom", "Custom Word"),
                   Variant("single", "One State")],
        states: [.full],
        controls: [.textLength, .choice("state", "State", PrinterStateBadge.State.allCases.map(\.rawValue), initial: "printing")],
        rules: [32, 35, 38, 39, 42],
        builtFrom: ["PrinterStateBadge", "Label", "LabelStyle", "PrinterStateSymbol", "Tokens.Color.Printer", ".symbolEffect(.breathe)", ".symbolEffect(.wiggle)",
                    ".contentTransition(.symbolEffect(.replace))", ".transition(.symbolEffect(.drawOn))", ".contentTransition(.numericText(value:))",
                    "Capsule"],
        usedIn: ["Printer tab", "Printers list", "Live Activity", "Widgets"],
        whenToUse: "Wherever a printer's state shows: its row, its page, the accessory, widgets.",
        whenNotToUse: "General status or results (a slice finished, a sync failed): use a label in the status colors. Never as a button.",
        motion: "The symbol language (see State Changes): heating's flame fills from the base up, printing breathes, paused replaces the printer, done draws its check on, an error wiggles once; ready and not connected are still. A detail that's a number rolls in place. The badge plays no haptic. With Reduce Motion the symbol cross-fades and nothing repeats.",
        snippet: "PrinterStateBadge(.printing, detail: Text(\"42%\"))"
    ) { context in
        PrinterStateBadgeStage(context: context)
    }

    static let sliceSummary = GalleryEntry(
        id: "kit.slice-summary", name: "Slice Summary",
        summary: "What a slice produced: time, filament and layers, and the slicer that made it.",
        group: .statusAndData, layer: .component,
        variants: [Variant("typical", "Typical"), Variant("warnings", "With Warnings"), Variant("meters", "Meters Only"),
                   Variant("short", "Short Print")],
        states: [.full, .loading],
        controls: [.textLength],
        rules: [35, 42, 44],
        builtFrom: ["SliceSummary", "ViewThatFits", "Duration.UnitsFormatStyle", "Measurement"],
        usedIn: ["Slice sheet", "Model page", "Print history"],
        whenToUse: "After a slice, and wherever a sliced plate is shown: every result says which slicer made it.",
        whenNotToUse: "A print that's running: its live time and progress belong to the printer's page and the accessory.",
        motion: "None of its own; figures appear with the result.",
        snippet: """
        SliceSummary(.init(printTime: .seconds(6_720), filamentGrams: 18.4, layers: 184,
                           slicer: "OrcaSlicer", slicerVersion: "2.5.3"))
        """
    ) { context in
        SliceSummaryStage(context: context)
    }

    static let codeBlock = GalleryEntry(
        id: "kit.code-block", name: "Code Block",
        summary: "Code in a solid well that scrolls sideways, with a Copy button.",
        group: .statusAndData, layer: .component,
        variants: [Variant("snippet", "Snippet"), Variant("one-line", "One Line"), Variant("long", "Long Lines")],
        states: [.full],
        rules: [35, 43, 33],
        builtFrom: ["CodeBlock", "ScrollView(.horizontal)", ".textSelection(.enabled)", ".contentTransition(.symbolEffect(.replace))",
                    ".sensoryFeedback(.success)"],
        usedIn: ["Gallery: entry page (Code)", "Printer setup (G-code macros)"],
        whenToUse: "Code or configuration someone copies: a snippet, a G-code macro, a Moonraker config line.",
        whenNotToUse: "Prose, or values someone edits: use text, or a TextEditor.",
        motion: "Copy turns into a check (symbol replace) with a success haptic.",
        snippet: "CodeBlock(snippet, copyTitle: Text(\"Copy\"), copiedTitle: Text(\"Copied\"))"
    ) { context in
        CodeBlockStage(context: context)
    }

    static let actionButton = GalleryEntry(
        id: "kit.action-button", name: "Action Button",
        summary: "The app's bordered buttons: one primary, the rest secondary, one size.",
        group: .formsAndInput, layer: .component,
        variants: [Variant("pair", "Pair"), Variant("primary", "Primary"), Variant("secondary", "Secondary"),
                   Variant("full-width", "Full Width"), Variant("empty-state", "In an Empty State")],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("symbol", "Symbol", true)],
        rules: [1, 23, 24, 43],
        builtFrom: [".actionButton(.primary)", ".actionButton(.secondary, fillsWidth:)", ".buttonStyle(.borderedProminent)",
                    ".buttonStyle(.bordered)", ".controlSize", ".buttonSizing(.flexible)"],
        usedIn: ["Gallery: What's New", "Gallery: empty states", "Slice sheet", "Model page", "Empty states"],
        whenToUse: "Every bordered button: primary for the one thing a page or card is for, secondary for the rest.",
        whenNotToUse: "Toolbar and bar buttons, list rows and menus: the system draws those. Not Now under a primary button stays plain text.",
        motion: "The system's press: the button dims and springs back.",
        snippet: """
        Button("Slice", systemImage: "square.stack.3d.up") { … }
            .actionButton(.primary)
        """
    ) { context in
        ActionButtonStage(context: context)
    }

    static let holdToConfirmButton = GalleryEntry(
        id: "kit.hold-to-confirm-button", name: "Hold-to-Confirm Button",
        summary: "Acts only after a press and hold, for things that can't be undone.",
        group: .formsAndInput, layer: .component,
        variants: [Variant("bar-destructive", "Bar, Destructive"), Variant("bar", "Bar"), Variant("ring", "Ring")],
        states: [.full, .disabled],
        controls: [.textLength, .choice("hold", "Hold for", ["0.5 s", "1 s", "2 s"], initial: "1 s")],
        rules: [21, 39, 42, 43],
        builtFrom: ["HoldToConfirmButton", ".onLongPressGesture(minimumDuration:)", ".sensoryFeedback(.impact(weight: .heavy))",
                    ".accessibilityAction(named:)"],
        usedIn: ["Printer tab (Cancel Print, Emergency Stop)"],
        whenToUse: "Stopping a printer or canceling a print: actions with physical results where a dialog would slow you at the wrong moment.",
        whenNotToUse: "Deleting or discarding: those ask with a confirmation dialog (rule 21). Never for anything reversible.",
        motion: "The fill grows across the bar, or the ring closes, for as long as it's held; letting go early drains it. It keeps its fill with Reduce Motion: the fill is the meaning.",
        snippet: """
        HoldToConfirmButton(Text("Cancel Print"), systemImage: "xmark.octagon", role: .destructive) {
            printer.cancel()
        }
        """
    ) { context in
        HoldToConfirmStage(context: context)
    }

    static let numberEntry = GalleryEntry(
        id: "kit.number-entry", name: "Number Entry",
        summary: "A number to type or step, with its unit, kept inside its range.",
        group: .formsAndInput, layer: .component,
        variants: [Variant("temperature", "Temperature"), Variant("layer-height", "Layer Height"),
                   Variant("percentage", "Percentage"), Variant("limit", "At the Limit")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [35, 43, 44],
        builtFrom: ["NumberEntry", "TextField(value:format:)", ".buttonRepeatBehavior(.enabled)", ".accessibilityAdjustableAction"],
        usedIn: ["Printer tab (temperatures)", "Slice settings", "Measure"],
        whenToUse: "A number someone sets exactly and nudges: temperatures, layer height, infill.",
        whenNotToUse: "A rough amount where the exact value doesn't matter: use a Slider. Choices from a few values: a Picker.",
        motion: "None of its own; holding a step button repeats.",
        snippet: "NumberEntry(Text(\"Nozzle\"), value: $nozzle, in: 0...300, step: 5, unit: \"°C\")"
    ) { context in
        NumberEntryStage(context: context)
    }
}

// MARK: - Printer state badge

private struct PrinterStateBadgeStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var progress = 0.42
    @State private var nozzle = 184

    var body: some View {
        Group {
            switch context.variant {
            case "detail":
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    PrinterStateBadge(.printing, detail: Text(progress, format: .percent.precision(.fractionLength(0))), rolling: progress)
                    PrinterStateBadge(.heating, detail: Text(verbatim: "\(nozzle) / 215 °C"), rolling: Double(nozzle))
                    PrinterStateBadge(.paused, detail: Text(verbatim: "77%"))
                    PrinterStateBadge(.done, detail: Text(verbatim: "1 h 52 m"))
                }
                .task {
                    guard !isThumbnail else { return }
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(1))
                        progress = progress >= 0.99 ? 0.1 : progress + 0.01
                        nozzle = nozzle >= 215 ? 184 : nozzle + 1
                    }
                }
            case "custom":
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    PrinterStateBadge(.error, label: Text(context.text("Halted")))
                    PrinterStateBadge(.heating, label: Text(context.text("Starting up")))
                    PrinterStateBadge(.idle, label: Text(context.text("Ready to print", long: "Ready to print the next plate")))
                }
            case "single":
                // Change the State control to see the badge arrive in each state.
                PrinterStateBadge(PrinterStateBadge.State(rawValue: context.choice("state")) ?? .printing)
            default:
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ForEach(PrinterStateBadge.State.allCases, id: \.self) { PrinterStateBadge($0) }
                }
            }
        }
        .accessibilityIdentifier(context.id("badge"))
    }
}

// MARK: - Slice summary

private struct SliceSummaryStage: View {
    let context: EntryContext

    private var values: SliceSummary.Values {
        switch context.variant {
        case "warnings":
            .init(printTime: .seconds(49_380), filamentGrams: 124, filamentMeters: 41.27, layers: 1_212,
                  slicer: "OrcaSlicer", slicerVersion: "2.5.3",
                  warnings: [context.text("Floating regions on layer 12"),
                             context.text("The model touches the bed edge", long: "The model touches the edge of the bed on the left")])
        case "meters":
            .init(printTime: .seconds(10_800), filamentMeters: 12.6, layers: 640, slicer: "OrcaSlicer", slicerVersion: "2.5.3")
        case "short":
            .init(printTime: .seconds(42), filamentGrams: 0.4, slicer: "Native (Beta)", slicerVersion: "0.1")
        default:
            .init(printTime: .seconds(6_720), filamentGrams: 18.4, filamentMeters: 6.1, layers: 184,
                  slicer: "OrcaSlicer", slicerVersion: "2.5.3")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            Text(context.text("Benchy")).font(.headline)
            SliceSummary(values)
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: 480, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .redacted(reason: context.state == .loading ? .placeholder : [])
        .accessibilityIdentifier(context.id("summary"))
    }
}

// MARK: - Code block

private struct CodeBlockStage: View {
    let context: EntryContext

    private var code: String {
        switch context.variant {
        case "one-line": "PrinterStateBadge(.printing, detail: Text(\"42%\"))"
        case "long":
            """
            [gcode_macro PRINT_START]
            gcode: G28 ; home all axes, then heat the bed to the first layer's temperature and wait for it before heating the nozzle
              M190 S{params.BED_TEMP|default(60)|float} ; wait for the bed
            """
        default:
            """
            HorizontalMenu([
                .init("all", title: Text("All"), count: 128),
                .init("models", title: Text("Models"), systemImage: "cube", count: 84),
            ], selection: $selection)
            """
        }
    }

    var body: some View {
        CodeBlock(code, copyTitle: Text("Copy"), copiedTitle: Text("Copied"))
            .frame(maxWidth: 560)
            .accessibilityIdentifier(context.id("code"))
    }
}

// MARK: - Action button

private struct ActionButtonStage: View {
    let context: EntryContext
    @State private var presses = 0

    var body: some View {
        Group {
            switch context.variant {
            case "primary":
                button("Slice", "square.stack.3d.up").actionButton(.primary)
            case "secondary":
                button("Print Again", "arrow.clockwise").actionButton(.secondary)
            case "full-width":
                VStack(spacing: Tokens.Spacing.s) {
                    button("Open on the Plate", "cube").actionButton(.primary, fillsWidth: true)
                    button("Add to Library", "folder.badge.plus").actionButton(.secondary, fillsWidth: true)
                    Button(context.text("Not Now")) { presses += 1 }
                }
                .frame(maxWidth: 420)
            case "empty-state":
                ContentUnavailableView {
                    Label(context.text("No Printer"), systemImage: "printer")
                } description: {
                    Text(context.text("Save G-code to print it from Files or an SD card."))
                } actions: {
                    button("Choose G-code…", "doc").actionButton(.primary)
                    Button(context.text("Set Up a Printer")) { presses += 1 }
                }
            default:
                HStack(spacing: Tokens.Spacing.s) {
                    button("Preview", "eye").actionButton(.secondary)
                    button("Print…", "printer").actionButton(.primary)
                }
            }
        }
        .disabled(context.state == .disabled)
        .sensoryFeedback(.impact(weight: .light), trigger: presses)
    }

    private func button(_ title: String, _ systemImage: String) -> some View {
        Button { presses += 1 } label: {
            if context.flag("symbol") {
                Label(context.text(title), systemImage: systemImage)
            } else {
                Text(context.text(title))
            }
        }
        .accessibilityIdentifier(context.id(title.lowercased().filter(\.isLetter)))
    }
}

// MARK: - Hold to confirm

private struct HoldToConfirmStage: View {
    let context: EntryContext
    @State private var confirmed = 0

    private var duration: Double {
        switch context.choice("hold") {
        case "0.5 s": Tokens.Motion.Duration.holdToConfirm / 2
        case "2 s": Tokens.Motion.Duration.holdToConfirm * 2
        default: Tokens.Motion.Duration.holdToConfirm
        }
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            switch context.variant {
            case "ring":
                HoldToConfirmButton(Text(context.text("Emergency Stop")), systemImage: "exclamationmark.octagon.fill",
                                    style: .ring, role: .destructive, duration: duration) { confirmed += 1 }
                    .accessibilityIdentifier(context.id("ring"))
            case "bar":
                HoldToConfirmButton(Text(context.text("Start Print", long: "Start printing on Ender 3 Pro")),
                                    systemImage: "play.fill", duration: duration) { confirmed += 1 }
                    .accessibilityIdentifier(context.id("bar"))
            default:
                HoldToConfirmButton(Text(context.text("Cancel Print", long: "Cancel the print on Ender 3 Pro")),
                                    systemImage: "xmark.octagon", role: .destructive, duration: duration) { confirmed += 1 }
                    .accessibilityIdentifier(context.id("bar"))
            }
            Text("Confirmed \(confirmed) times")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText(value: Double(confirmed)))
                .paced(value: confirmed)
        }
        .frame(maxWidth: 420)
        .disabled(context.state == .disabled)
    }
}

// MARK: - Number entry

private struct NumberEntryStage: View {
    let context: EntryContext
    @State private var nozzle = 215.0
    @State private var layerHeight = 0.2
    @State private var infill = 15.0
    @State private var bed = 120.0

    var body: some View {
        Group {
            switch context.variant {
            case "layer-height":
                NumberEntry(Text(context.text("Layer height")), value: $layerHeight, in: 0.04...0.32, step: 0.04,
                            unit: "mm", fractionDigits: 2)
            case "percentage":
                NumberEntry(Text(context.text("Infill")), value: $infill, in: 0...100, step: 5, unit: "%")
            case "limit":
                NumberEntry(Text(context.text("Bed")), value: $bed, in: 0...120, step: 5, unit: "°C")
            default:
                NumberEntry(Text(context.text("Nozzle")), value: $nozzle, in: 0...300, step: 5, unit: "°C")
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: 480)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .disabled(context.state == .disabled)
        .accessibilityIdentifier(context.id("entry"))
    }
}
