// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FoundationsView {
    /// The symbol language (each meaning, its symbol and its effect, playing), the rendering
    /// modes, variable values, and the full-colour icon tiles. Effects play at the Gallery's
    /// motion speed and stop when motion is reduced.
    struct SymbolsPage: View {
        @Environment(\.forgeMotion) private var motion
        @State private var beat = 0
        @State private var drawn = true
        @State private var heat = 0.3
        @State private var fanSpeed = 0.6
        @State private var level = 0.65
        @State private var drawsValue = false

        private var plays: Bool { !motion.reduced && motion.speed > 0 }
        private var options: SymbolEffectOptions { motion.speed == 1 ? .default : .speed(max(motion.speed, 0.01)) }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    language
                    renderingModes
                    variableValues
                    tiles
                    customSymbols
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .pageControls("Symbols") {
                Button("Play All", systemImage: "play.fill") { play() }
                    .disabled(!plays)
                LabeledContent("Fan speed") {
                    Slider(value: $fanSpeed, in: 0...1) { Text("Fan speed") }
                }
                LabeledContent("Variable value") {
                    Slider(value: $level, in: 0...1) { Text("Variable value") }
                }
                Picker("Variable mode", selection: $drawsValue) {
                    Text("Color").tag(false)
                    Text("Draw").tag(true)
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Play All", systemImage: "play.fill") { play() }
                        .disabled(!plays)
                        .accessibilityIdentifier("foundations.symbols.play")
                }
            }
            .task(id: plays) {
                guard plays else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(motion.duration(2.4)))
                    play()
                }
            }
        }

        private func play() {
            beat += 1
            heat = heat >= 0.95 ? 0.2 : min(1, heat + 0.2)
            drawn = false
            Task {
                try? await Task.sleep(for: .seconds(motion.duration(0.25)))
                withAnimation { drawn = true }
            }
        }

        // MARK: Language

        private var language: some View {
            Block(Text("The symbol language"),
                  note: Text("Each meaning gets one symbol and one behaviour, used everywhere. \(plays ? Text("Playing at \(Text(motion.name)).") : Text("Motion is reduced, so each shows still, and the state is in its word."))")) {
                VStack(spacing: 0) {
                    meaning("Idle", "printer", "Still") {
                        Image(systemName: "printer").foregroundStyle(Tokens.Color.Printer.idle)
                    }
                    meaning("Heating", "flame", "Variable color, rising") {
                        Image(systemName: "flame")
                            .symbolEffect(.variableColor.cumulative.nonReversing, options: options, isActive: plays)
                            .foregroundStyle(Tokens.Color.Printer.heating)
                    }
                    meaning("Printing", "printer", "Breathing") {
                        Image(systemName: "printer")
                            .symbolEffect(.breathe, options: options, isActive: plays)
                            .foregroundStyle(Tokens.Color.Printer.printing)
                    }
                    meaning("Paused", "printer → pause", "Replace") {
                        Image(systemName: plays && beat.isMultiple(of: 2) ? "printer" : "pause")
                            .contentTransition(.symbolEffect(.replace, options: options))
                            .foregroundStyle(Tokens.Color.Printer.paused)
                    }
                    meaning("Done", "checkmark", "Drawn on") {
                        ZStack {
                            if drawn || !plays {
                                Image(systemName: "checkmark")
                                    .transition(.symbolEffect(.drawOn, options: options))
                            }
                        }
                        .foregroundStyle(Tokens.Color.Printer.done)
                    }
                    meaning("Error", "exclamationmark.triangle", "Wiggles once") {
                        Image(systemName: "exclamationmark.triangle")
                            .symbolEffect(.wiggle, options: options, value: plays ? beat : 0)
                            .foregroundStyle(Tokens.Color.Printer.error)
                    }
                    meaning("Temperature", "thermometer.variable", "Value: current ÷ target, on the heat scale") {
                        Image(systemName: "thermometer.variable", variableValue: heat)
                            .foregroundStyle(heatColour)
                            .paced(value: heat)
                    }
                    meaning("Fan", "fan", "Rotating with speed") {
                        Image(systemName: "fan")
                            .symbolEffect(.rotate, options: plays ? options.speed(0.4 + fanSpeed * 1.6) : options,
                                          isActive: plays && fanSpeed > 0)
                            .foregroundStyle(.secondary)
                            .id(Int(fanSpeed * 10))
                    }
                    meaning("AI", "sparkles", "Bounce") {
                        Image(systemName: "sparkles").symbolEffect(.bounce, options: options, value: plays ? beat : 0)
                            .foregroundStyle(.purple)
                    }
                    meaning("Measure", "ruler · level", "Bounce") {
                        HStack(spacing: Tokens.Spacing.s) {
                            Image(systemName: "ruler")
                            Image(systemName: "level")
                        }
                        .symbolEffect(.bounce.byLayer, options: options, value: plays ? beat : 0)
                        .foregroundStyle(.orange)
                    }
                    meaning("Scan", "camera.viewfinder", "Bounce") {
                        Image(systemName: "camera.viewfinder").symbolEffect(.bounce, options: options, value: plays ? beat : 0)
                            .foregroundStyle(.blue)
                    }
                    meaning("Generate", "wand.and.stars", "Bounce", last: true) {
                        Image(systemName: "wand.and.stars").symbolEffect(.bounce, options: options, value: plays ? beat : 0)
                            .foregroundStyle(.mint)
                    }
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                LabeledContent {
                    Slider(value: $fanSpeed, in: 0...1) { Text("Fan speed") }
                        .frame(maxWidth: 240)
                        .accessibilityIdentifier("foundations.symbols.fan")
                } label: {
                    Label("Fan speed", systemImage: "fan")
                }
                .padding(Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        /// The heat scale's colour for the thermometer's value.
        private var heatColour: AdaptiveColor {
            let stops = Tokens.Brand.Temperature.all
            return stops[min(stops.count - 1, Int(heat * Double(stops.count)))]
        }

        private func meaning(_ name: LocalizedStringResource, _ symbol: String, _ effect: LocalizedStringResource,
                             last: Bool = false, @ViewBuilder _ glyph: () -> some View) -> some View {
            VStack(spacing: 0) {
                HStack(spacing: Tokens.Spacing.l) {
                    glyph()
                        .font(.title)
                        .frame(minWidth: Tokens.Size.hitTarget * 1.2, minHeight: Tokens.Size.hitTarget)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(name).font(.headline)
                        Text(verbatim: symbol).font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: Tokens.Spacing.s)
                    Text(effect).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                }
                .padding(.vertical, Tokens.Spacing.s)
                .accessibilityElement(children: .combine)
                if !last { Divider() }
            }
        }

        // MARK: Rendering modes

        private static let modeSymbols = ["printer.fill.and.paper.fill", "exclamationmark.triangle.fill", "thermometer.sun.fill",
                                          "externaldrive.fill.badge.checkmark", "cloud.sun.rain.fill"]

        private var renderingModes: some View {
            Block(Text("Rendering modes"), note: Text("Monochrome and hierarchical for actions; palette, multicolor and gradient where color is meaning (rule 36).")) {
                ScrollView(.horizontal) {
                    Grid(horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.m) {
                        GridRow {
                            ForEach(["Monochrome", "Hierarchical", "Palette", "Multicolor", "Gradient"], id: \.self) { mode in
                                Text(LocalizedStringKey(mode)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }
                        }
                        ForEach(Self.modeSymbols, id: \.self) { name in
                            GridRow {
                                Image(systemName: name).symbolRenderingMode(.monochrome).foregroundStyle(.tint)
                                Image(systemName: name).symbolRenderingMode(.hierarchical).foregroundStyle(.tint)
                                Image(systemName: name).symbolRenderingMode(.palette)
                                    .foregroundStyle(Tokens.Color.accent, Tokens.Brand.tertiary, Tokens.Brand.secondary)
                                Image(systemName: name).symbolRenderingMode(.multicolor)
                                Image(systemName: name).symbolRenderingMode(.monochrome).symbolColorRenderingMode(.gradient)
                                    .foregroundStyle(.tint)
                            }
                            .font(.largeTitle)
                        }
                    }
                    .padding(Tokens.Spacing.l)
                }
                .scrollIndicators(.hidden)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        // MARK: Variable values

        private var variableValues: some View {
            Block(Text("Variable values"), note: Text("A value from 0 to 1 lights a symbol's layers in turn, or draws them (Draw).")) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    HStack(spacing: Tokens.Spacing.xl) {
                        ForEach(["thermometer.variable", "wifi", "speaker.wave.3.fill", "cellularbars", "chart.bar.fill"], id: \.self) { name in
                            Image(systemName: name, variableValue: level)
                        }
                    }
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                    .symbolVariableValueMode(drawsValue ? .draw : .color)
                    Slider(value: $level, in: 0...1) { Text("Value") }
                        .accessibilityIdentifier("foundations.symbols.value")
                    Picker("Mode", selection: $drawsValue) {
                        Text("Color").tag(false)
                        Text("Draw").tag(true)
                    }
                    .tabsPickerStyle()
                }
                .padding(Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        // MARK: Tiles

        private static let identities: [(LocalizedStringResource, String, Color)] = [
            ("Printers", "printer.fill", .blue), ("Connectors", "cable.connector", .indigo),
            ("Filament", "circle.circle.fill", .orange), ("Discover", "safari.fill", .teal),
            ("Captures", "camera.viewfinder", .pink), ("AI", "sparkles", .purple),
            ("Measure", "ruler.fill", .yellow), ("Settings", "gearshape.fill", .gray),
        ]

        private var tiles: some View {
            Block(Text("Full-color icon tiles"), note: Text("Things with an identity: printers, connectors, materials, sources, settings sections (IconTile, rule 36).")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.l) {
                    ForEach(Array(Self.identities.enumerated()), id: \.offset) { _, identity in
                        VStack(spacing: Tokens.Spacing.xs) {
                            IconTile(systemImage: identity.1, color: identity.2, size: .large)
                            Text(identity.0).font(.caption).multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        private var customSymbols: some View {
            Block(Text("Our custom symbols"), note: nil) {
                HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                    Image(systemName: "pencil.and.scribble").font(.title2).foregroundStyle(.secondary)
                    Text("Coming in Phase 0b: nozzle, hotend, spool, layers, bed mesh and the rest, drawn from scratch in Apple's custom-symbol template, never modified from Apple's (rule 37). They'll live in forge design/icons/ and show here with the same effects.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }
    }
}
