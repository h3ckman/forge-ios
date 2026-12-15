// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension SymbolEntries {
    static let customSymbols = GalleryEntry(
        id: "kit.custom-symbols", name: "Custom Symbols",
        summary: "Thingforge's own symbols for printing things SF Symbols doesn't have: nozzle, spool, layers, bed mesh and more.",
        group: .listsAndRows, layer: .component, status: .needsReview,
        variants: [Variant("grid", "Grid"), Variant("modes", "Rendering Modes"), Variant("weights", "Weights"),
                   Variant("tiles", "In Icon Tiles"), Variant("buttons", "In Buttons"), Variant("pairs", "Beside Apple's")],
        states: [.full, .disabled],
        controls: [.choice("weight", "Weight", SymbolWeight.allCases.map(\.rawValue), initial: SymbolWeight.regular.rawValue),
                   .choice("look", "Rendering", SymbolLook.allCases.map(\.rawValue), initial: SymbolLook.hierarchical.rawValue),
                   .choice("scale", "Scale", SymbolScale.allCases.map(\.rawValue), initial: SymbolScale.medium.rawValue),
                   .toggle("names", "Names", true)],
        rules: [35, 36, 37, 41, 43],
        builtFrom: ["Image(ForgeSymbol.spool)", "Image(_:variableValue:)", "Label(_:forgeSymbol:)", "IconTile(image:color:)",
                    ".symbolRenderingMode(_:)", ".symbolColorRenderingMode(.gradient)", ".font(_:).weight(_:)", ".imageScale(_:)",
                    "Symbols.xcassets (.symbolset)"],
        usedIn: ["Printer tab (hot end, bed, filament, fan)", "Calibration (bed mesh, Z offset, first layer)",
                 "Slicing settings (supports, infill, brim)", "Projects (G-code and model files)", "Create (scan)",
                 "Filament (spools)"],
        whenToUse: "A printing thing that needs a symbol and SF Symbols has none: a part of the printer, a slicer feature, a file Thingforge makes. Use it exactly as you'd use an SF Symbol, with the same modifiers.",
        whenNotToUse: "Anything SF Symbols already covers (share, add, settings, a document, a camera): use Apple's, by name. Never redraw or modify one of Apple's symbols (rule 37). Not for the brand: that's the Thingforge glyph.",
        motion: "They take every symbol effect, as Apple's do: bounce, pulse, breathe, wiggle, rotate, replace, appear and disappear, and variable color on the bed and the layers. Draw On needs Draw guide points, which come when the shapes are refined in the SF Symbols app. With Reduce Motion they hold still.",
        snippet: """
        Image(ForgeSymbol.spool)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.secondary, filament.color)
        Image(ForgeSymbol.layers, variableValue: progress)
        Label("Bed Mesh", forgeSymbol: .bedMesh)
        IconTile(image: Image(ForgeSymbol.hotEnd), color: .red)
        """,
        stage: .inline(minHeight: 320),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CustomSymbolsStage(context: context)
    }
}

private struct CustomSymbolsStage: View {
    let context: EntryContext

    private var weight: SymbolWeight { SymbolWeight(rawValue: context.choice("weight")) ?? .regular }
    private var look: SymbolLook { SymbolLook(rawValue: context.choice("look")) ?? .hierarchical }
    private var scale: SymbolScale { SymbolScale(rawValue: context.choice("scale")) ?? .medium }
    private var disabled: Bool { context.state == .disabled }

    var body: some View {
        Group {
            switch context.variant {
            case "modes": modes
            case "weights": weights
            case "tiles": tiles
            case "buttons": buttons
            case "pairs": pairs
            default:
                CustomSymbolGrid(weight: weight.weight, scale: scale.scale, look: look, showsNames: context.flag("names"))
            }
        }
        .disabled(disabled)
        .frame(maxWidth: 720)
        .accessibilityIdentifier(context.id("symbols"))
    }

    // MARK: Rendering modes: four symbols in every mode

    private static let modeSymbols: [ForgeSymbol] = [.spool, .hotEnd, .printHead, .scan, .enclosure, .firstLayer]

    private var modes: some View {
        Grid(horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.m) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(SymbolLook.allCases) { mode in
                    Text(mode.name).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            ForEach(Self.modeSymbols) { symbol in
                GridRow {
                    Text(context.text(symbol.title)).font(.caption).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(SymbolLook.allCases) { mode in
                        Image(symbol).symbolLook(mode)
                            .font(.title2.weight(weight.weight)).imageScale(scale.scale)
                            .accessibilityLabel(Text("\(symbol.title), \(Text(mode.name))"))
                    }
                }
            }
        }
    }

    // MARK: Weights: ultralight to black, interpolated from three masters

    private static let weightSymbols: [ForgeSymbol] = [.nozzle, .spool, .bedMesh, .gcodeFile]

    private var weights: some View {
        ScrollView(.horizontal) {
            Grid(horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.m) {
                GridRow {
                    ForEach(SymbolWeight.allCases) { weight in
                        Text(weight.name).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                ForEach(Self.weightSymbols) { symbol in
                    GridRow {
                        ForEach(SymbolWeight.allCases) { weight in
                            Image(symbol).font(.title.weight(weight.weight)).imageScale(scale.scale).symbolLook(look)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(symbol.title) in every weight"))
                }
                GridRow {
                    ForEach(SymbolWeight.allCases) { weight in
                        Text(verbatim: "Aa").font(.title.weight(weight.weight)).foregroundStyle(.secondary)
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(.vertical, Tokens.Spacing.s)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: In icon tiles: identities, full color (rule 36)

    private static let tileSymbols: [(ForgeSymbol, Color)] = [
        (.hotEnd, .red), (.bed, .orange), (.spool, .yellow), (.bedMesh, .teal),
        (.zOffset, .blue), (.support, .indigo), (.scan, .pink), (.enclosure, .gray),
    ]

    private var tiles: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Tokens.Size.hitTarget * 2), spacing: Tokens.Spacing.m)],
                      spacing: Tokens.Spacing.l) {
                ForEach(Self.tileSymbols, id: \.0) { symbol, color in
                    VStack(spacing: Tokens.Spacing.xs) {
                        IconTile(image: Image(symbol), color: color, size: .large)
                        if context.flag("names") {
                            Text(context.text(symbol.title)).font(.caption).multilineTextAlignment(.center)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(symbol.title))
                }
            }
            VStack(spacing: 0) {
                tileRow(.hotEnd, .red, title: context.text("Hot End"), detail: context.temperature(215))
                Divider().padding(.leading, Tokens.Size.hitTarget + Tokens.Spacing.m)
                tileRow(.bedMesh, .teal, title: context.text("Bed Mesh"), detail: context.text("Probed today", long: "Probed this morning, 25 points"))
                Divider().padding(.leading, Tokens.Size.hitTarget + Tokens.Spacing.m)
                tileRow(.spool, .yellow, title: context.text("Filament"), detail: context.text(context.filaments.first?.name ?? "None"))
            }
            .padding(.horizontal, Tokens.Spacing.l)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
    }

    private func tileRow(_ symbol: ForgeSymbol, _ color: Color, title: String, detail: String) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(image: Image(symbol), color: color)
            Text(title)
            Spacer(minLength: Tokens.Spacing.s)
            Text(detail).foregroundStyle(.secondary).lineLimit(1)
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .frame(minHeight: Tokens.Size.hitTarget)
        .padding(.vertical, Tokens.Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    // MARK: In buttons: actions, flat (rule 36)

    private var buttons: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            FlowLayout(spacing: Tokens.Spacing.m, lineSpacing: Tokens.Spacing.m) {
                Button {} label: { Label(Text(context.text("Probe Bed Mesh")), forgeSymbol: .bedMesh) }
                    .buttonStyle(.borderedProminent)
                Button {} label: { Label(Text(context.text("Adjust Z Offset")), forgeSymbol: .zOffset) }
                    .buttonStyle(.glass)
                Button {} label: { Label(Text(context.text("Load Filament")), forgeSymbol: .filament) }
                    .buttonStyle(.bordered)
                Button {} label: { Label(Text(context.text("Print First Layer Test")), forgeSymbol: .firstLayer) }
                    .buttonStyle(.bordered)
            }
            .font(.body.weight(weight.weight))
            .imageScale(scale.scale)
            HStack(spacing: Tokens.Spacing.s) {
                GlassEffectContainer {
                    HStack(spacing: Tokens.Spacing.s) {
                        ForEach([ForgeSymbol.support, .infill, .brim], id: \.self) { symbol in
                            Button {} label: { Label(Text(context.text(symbol.title)), forgeSymbol: symbol) }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.glass)
                        }
                    }
                }
                Text(context.text("Slicer features, icon only, with VoiceOver names")).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Beside Apple's: the same weight and size

    private var pairs: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            ForEach(SymbolPairs.all, id: \.ours) { pair in
                HStack(spacing: Tokens.Spacing.l) {
                    Image(systemName: pair.apple).frame(minWidth: Tokens.Size.hitTarget)
                    Image(pair.ours).frame(minWidth: Tokens.Size.hitTarget)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(context.text(pair.ours.title)).font(.subheadline)
                        Text(verbatim: "\(pair.apple) · \(pair.ours.rawValue)").font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                }
                .font(.title.weight(weight.weight))
                .imageScale(scale.scale)
                .symbolLook(look)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Apple's \(pair.apple) beside our \(pair.ours.title)"))
            }
            SymbolLoadCheck()
        }
    }
}
