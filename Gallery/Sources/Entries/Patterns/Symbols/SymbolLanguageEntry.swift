// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension SymbolEntries {
    static let symbolLanguage = GalleryEntry(
        id: "kit.symbol-language", name: "Symbol Language",
        summary: "One symbol and one behavior for each meaning: printer states, temperatures, the fan, filament, progress and Create's tools.",
        group: .statusAndData, layer: .component, status: .needsReview,
        variants: [Variant("states", "Printer States"), Variant("temperature", "Temperature"), Variant("fan", "Fan"),
                   Variant("filament", "Filament"), Variant("progress", "Progress"), Variant("create", "Create")],
        states: [.full, .empty, .disabled],
        controls: [.toggle("live", "Live", true), .toggle("haptics", "Haptics", true),
                   .choice("size", "Size", ["Body", "Title", "Large Title"], initial: "Large Title"), .textLength],
        rules: [32, 36, 38, 39, 42, 43],
        builtFrom: ["SymbolMeaning", "MeaningSymbol", ".symbolEffect(_:options:isActive:)", ".symbolEffect(_:options:value:)",
                    ".contentTransition(.symbolEffect(.replace))", "SymbolEffectTransition.symbolEffect(.drawOn)",
                    "Image(systemName:variableValue:)", ".sensoryFeedback(trigger:_:)", "HeatScale.color(at:)",
                    "SymbolCaptionLabelStyle"],
        usedIn: ["Printer tab (state, temperatures, fan)", "Printers list", "The print Live Activity",
                 "Filament", "Create's tool picker", "PrinterStateBadge"],
        whenToUse: "Any time one of these meanings shows as a symbol: take it from SymbolMeaning, so it looks and moves the same on every screen. Turn haptics on for the one symbol the person is watching.",
        whenNotToUse: "A symbol with no meaning in the language (an action, a section): use the SF Symbol directly. Don't add a second symbol or behavior for a meaning that has one; change the language instead.",
        motion: "Heating rises in variable color, printing breathes, paused replaces the symbol, done draws its check on, an error wiggles once, the fan turns at its speed, values ease to their new level, and Create's tools bounce when used. With Reduce Motion nothing moves on its own, a new symbol fades in, and values land at once; each state still has its own symbol and color.",
        snippet: """
        MeaningSymbol(.printerState(printer.state), haptics: true)
        MeaningSymbol(.temperature(current: nozzle, target: 215))
        MeaningSymbol(.fan(speed: fan))
        MeaningSymbol(.filament(color: spool.color, name: spool.name))
        MeaningSymbol(.progress(job.progress))
        MeaningSymbol(.create(.generate), trigger: uses)
        """,
        stage: .inline(minHeight: 320),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SymbolLanguageStage(context: context)
    }
}

private struct SymbolLanguageStage: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.forgeMotion) private var motion
    @State private var tick = 0

    private var live: Bool { context.flag("live") && context.state == .full && !isSnapshot && !isThumbnail }
    private var haptics: Bool { context.flag("haptics") && !isThumbnail }
    private var isEmpty: Bool { context.state == .empty }

    private var font: Font {
        switch context.choice("size") {
        case "Body": .body
        case "Title": .title
        default: .largeTitle
        }
    }

    var body: some View {
        Group {
            switch context.variant {
            case "temperature": temperature
            case "fan": fan
            case "filament": filament
            case "progress": progress
            case "create": create
            default: states
            }
        }
        .disabled(context.state == .disabled)
        .frame(maxWidth: 640)
        .task(id: live) {
            guard live else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(motion.duration(1.8), 0.6)))
                if Task.isCancelled { break }
                tick += 1
            }
        }
        .accessibilityIdentifier(context.id("language"))
    }

    // MARK: Printer states: one printer touring its states, and every state at rest

    private static let journey: [PrinterStateBadge.State] = [.idle, .heating, .printing, .paused, .printing, .done, .error]

    private var states: some View {
        let state = isEmpty ? PrinterStateBadge.State.offline : Self.journey[tick % Self.journey.count]
        let printer = context.printers.first
        return VStack(spacing: Tokens.Spacing.xl) {
            HStack(spacing: Tokens.Spacing.l) {
                MeaningSymbol(.printerState(state), haptics: haptics)
                    .font(font)
                    .imageScale(.large)
                    .frame(minWidth: Tokens.Size.hitTarget * 2, minHeight: Tokens.Size.hitTarget * 2)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text(context.text(printer?.name ?? "Ender 3 Pro", long: "Ender 3 Pro in the workshop")).font(.headline)
                    PrinterStateBadge(state)
                    Text(SymbolMeaning.printerState(state).behavior.motionDescription).font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: Tokens.Spacing.l) {
                ForEach(PrinterStateBadge.State.allCases, id: \.self) { state in
                    Label {
                        Text(state.title).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                    } icon: {
                        MeaningSymbol(.printerState(state))
                    }
                }
            }
            .font(.title2)
            .labelStyle(.symbolCaption)
        }
    }

    // MARK: Temperature: the nozzle and bed heating toward their targets

    private var temperature: some View {
        let nozzleTarget = Double(context.filaments.first?.nozzle ?? 210)
        let bedTarget = Double(context.filaments.first?.bed ?? 60)
        let step = Double(tick % 12) / 11
        return HStack(spacing: Tokens.Spacing.xxl) {
            heater(context.text("Nozzle"), current: isEmpty ? 0 : 25 + (nozzleTarget - 25) * step, target: isEmpty ? 0 : nozzleTarget)
            heater(context.text("Bed"), current: isEmpty ? 0 : 25 + (bedTarget - 25) * min(step * 1.4, 1), target: isEmpty ? 0 : bedTarget)
        }
    }

    private func heater(_ name: String, current: Double, target: Double) -> some View {
        Label {
            VStack(spacing: Tokens.Spacing.xxs) {
                Text(name).font(.headline)
                Text(verbatim: target > 0 ? "\(context.temperature(current)) / \(context.temperature(target))" : context.text("Off"))
                    .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: current))
                    .paced(value: current)
            }
        } icon: {
            MeaningSymbol(.temperature(current: current, target: target), haptics: haptics).imageScale(.large)
        }
        .font(font)
        .labelStyle(.symbolCaption)
        .frame(minWidth: Tokens.Size.hitTarget * 3)
    }

    // MARK: Fan: off, a breeze, and full

    private var fan: some View {
        let live = Double((tick / 2) % 5) / 4
        return HStack(spacing: Tokens.Spacing.xxl) {
            fanColumn(context.text("Part cooling"), speed: isEmpty ? 0 : live)
            fanColumn(context.text("Hot end"), speed: isEmpty ? 0 : 1)
            fanColumn(context.text("Enclosure"), speed: isEmpty ? 0 : 0.3)
        }
    }

    private func fanColumn(_ name: String, speed: Double) -> some View {
        Label {
            VStack(spacing: Tokens.Spacing.xxs) {
                Text(name).font(.headline)
                Text(speed, format: .percent.precision(.fractionLength(0))).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            }
        } icon: {
            MeaningSymbol(.fan(speed: speed))
        }
        .font(font)
        .labelStyle(.symbolCaption)
        .frame(minWidth: Tokens.Size.hitTarget * 2)
    }

    // MARK: Filament: the loaded spool swapping, and the shelf in real colors

    private var filament: some View {
        let spools = context.filaments
        let loaded = spools.isEmpty ? nil : spools[tick / 2 % spools.count]
        return VStack(spacing: Tokens.Spacing.xl) {
            HStack(spacing: Tokens.Spacing.l) {
                MeaningSymbol(.filament(color: loaded?.color ?? .secondary, name: loaded?.name), haptics: haptics)
                    .font(font).imageScale(.large)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Loaded")).font(.caption).foregroundStyle(.secondary)
                    Text(context.text(loaded?.name ?? "No filament")).font(.headline)
                    if let loaded {
                        Text(verbatim: "\(loaded.material) · \(context.temperature(Double(loaded.nozzle)))").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            if !spools.isEmpty {
                FlowLayout(spacing: Tokens.Spacing.l) {
                    ForEach(spools) { spool in
                        Label {
                            Text(context.text(spool.material)).foregroundStyle(.secondary)
                        } icon: {
                            MeaningSymbol(.filament(color: spool.color, name: spool.name))
                        }
                    }
                }
                .font(.title)
                .labelStyle(.symbolCaption)
            }
        }
    }

    // MARK: Progress: a print's layers lighting up

    private var progress: some View {
        let fraction = isEmpty ? 0 : Double(tick % 21) / 20
        return HStack(spacing: Tokens.Spacing.l) {
            MeaningSymbol(.progress(fraction)).font(font).imageScale(.large)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(context.text("tower.3mf")).font(.headline)
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.title2.weight(.semibold)).monospacedDigit()
                    .contentTransition(.numericText(value: fraction))
                    .paced(value: fraction)
                ProgressView(value: fraction).frame(minWidth: Tokens.Size.hitTarget * 3)
            }
        }
    }

    // MARK: Create: the tools, flat in the accent, bouncing when used

    /// How many times the tool at `index` has had its turn: each tool bounces once in turn.
    private func turns(of index: Int) -> Int {
        let count = SymbolMeaning.CreateTool.allCases.count
        return (tick + count - 1 - index) / count
    }

    private var create: some View {
        GlassEffectContainer {
            HStack(spacing: Tokens.Spacing.m) {
                ForEach(Array(SymbolMeaning.CreateTool.allCases.enumerated()), id: \.element) { index, tool in
                    Button {} label: {
                        Label {
                            Text(context.text(tool.title))
                        } icon: {
                            MeaningSymbol(.create(tool), trigger: turns(of: index))
                        }
                    }
                    .font(.title2)
                    .labelStyle(.symbolCaption)
                    .buttonStyle(.glass)
                }
            }
        }
    }
}
