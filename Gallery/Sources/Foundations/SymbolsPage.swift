// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FoundationsView {
    /// SF Symbols as Thingforge uses them: the symbol language playing (ForgeUI's
    /// `SymbolMeaning` and `MeaningSymbol`), Apple's variants, rendering modes, variable color
    /// and every symbol effect beside its Reduce Motion version, combinations, the full-color
    /// versus flat rule (36), and our own symbols. Effects play at the Gallery's motion speed
    /// and hold still when motion is reduced.
    struct SymbolsPage: View {
        @Environment(\.forgeMotion) private var motion
        @Environment(\.isGallerySnapshot) private var isSnapshot
        @Environment(\.sampleConditions) private var conditions
        @Environment(\.dynamicTypeSize) private var typeSize
        @State private var beat = 0
        @State private var state: PrinterStateBadge.State = .heating
        @State private var touring = true
        @State private var stop = 0
        @State private var haptics = true
        @State private var heat = 0.62
        @State private var fanSpeed = 0.6
        @State private var progress = 0.42
        @State private var filament = 0
        @State private var level = 0.65
        @State private var drawsValue = false
        @State private var weight: SymbolWeight = .regular
        @State private var look: SymbolLook = .hierarchical
        @State private var scale: SymbolScale = .medium

        /// A print from start to finish, then one that fails, as the tour plays it.
        private static let journey: [PrinterStateBadge.State] = [.idle, .heating, .printing, .paused, .printing, .done,
                                                                  .idle, .heating, .printing, .error]
        private static let nozzleTarget = 215.0

        private var plays: Bool { !motion.reduced && motion.speed > 0 && !isSnapshot }

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    hero
                    language
                    VariantsBlock()
                    renderingModes
                    variableValues
                    EffectsBlock(beat: beat)
                    combinations
                    fullColorOrFlat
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
                Toggle("Tour the printer states", isOn: $touring)
                Toggle("Haptics", isOn: $haptics)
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
                Picker("Weight", selection: $weight) {
                    ForEach(SymbolWeight.allCases) { Text($0.name).tag($0) }
                }
                Picker("Rendering", selection: $look) {
                    ForEach(SymbolLook.allCases) { Text($0.name).tag($0) }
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
                    if Task.isCancelled { break }
                    play()
                }
            }
            .task(id: touring && !isSnapshot) {
                guard touring, !isSnapshot else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(max(motion.duration(2.2), 1.2)))
                    if Task.isCancelled { break }
                    stop = (stop + 1) % Self.journey.count
                    state = Self.journey[stop]
                }
            }
        }

        private func play() {
            beat += 1
        }

        // MARK: Hero: the language, playing

        private var hero: some View {
            let meaning = SymbolMeaning.printerState(state)
            let printer = Samples.printers[1]
            return Block(Text("The symbol language"),
                         note: Text("Each meaning gets one symbol and one behavior, used everywhere: ForgeUI's SymbolMeaning, drawn by MeaningSymbol with Apple's own symbol effects. \(plays ? Text("Playing at \(Text(motion.name)).") : Text("Motion is reduced, so each symbol holds still or fades, and the state is in its word."))")) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: Tokens.Spacing.xl) {
                        heroSymbol(meaning)
                        heroDetail(meaning, printer: printer)
                    }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                        heroSymbol(meaning)
                        heroDetail(meaning, printer: printer)
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        private func heroSymbol(_ meaning: SymbolMeaning) -> some View {
            MeaningSymbol(meaning, trigger: beat, haptics: haptics)
                .font(.largeTitle)
                .imageScale(.large)
                .frame(minWidth: Tokens.Size.hitTarget * 2.5, minHeight: Tokens.Size.hitTarget * 2.5)
                .background(Color(state.color).opacity(0.12), in: .rect(cornerRadius: Tokens.Radius.l))
                .accessibilityIdentifier("foundations.symbols.hero")
        }

        private func heroDetail(_ meaning: SymbolMeaning, printer: Samples.Printer) -> some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(printer.name).textRole(.title).font(.title3.weight(.semibold))
                PrinterStateBadge(state)
                Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.xxs) {
                    GridRow {
                        Text("Symbol").foregroundStyle(.secondary)
                        Text(verbatim: meaning.glyph.name).monospaced()
                    }
                    GridRow {
                        Text("Moves").foregroundStyle(.secondary)
                        Text(meaning.behavior.motionDescription)
                    }
                    GridRow {
                        Text("Reduce Motion").foregroundStyle(.secondary)
                        Text(meaning.behavior.reducedDescription)
                    }
                    GridRow {
                        Text("Haptic").foregroundStyle(.secondary)
                        Text(Self.hapticName(state))
                    }
                }
                .font(.footnote)
                Picker("State", selection: Binding(get: { state }, set: { touring = false; state = $0 })) {
                    ForEach(PrinterStateBadge.State.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("foundations.symbols.state")
                HStack(spacing: Tokens.Spacing.s) {
                    Toggle(isOn: $touring) { Label("Tour", systemImage: "play.circle") }
                        .toggleStyle(.button)
                    Toggle(isOn: $haptics) { Label("Haptics", systemImage: "hand.tap") }
                        .toggleStyle(.button)
                }
                .buttonStyle(.bordered)
            }
        }

        private static func hapticName(_ state: PrinterStateBadge.State) -> LocalizedStringResource {
            switch state {
            case .done: "Success"
            case .error: "Error"
            case .paused: "Medium impact"
            case .heating, .printing: "Soft impact"
            case .idle, .offline: "None: nothing happened to the print"
            }
        }

        // MARK: The language, row by row

        private var language: some View {
            Block(Text("Every meaning"),
                  note: Text("Printer states in their printer colors, values on the heat scale or as layers lighting up, and Create's tools flat in the accent, since they're things you do.")) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    languageSection(Text("Printer states")) {
                        ForEach(Array(PrinterStateBadge.State.allCases.enumerated()), id: \.element) { index, state in
                            meaningRow(.printerState(state), last: index == PrinterStateBadge.State.allCases.count - 1)
                        }
                    }
                    languageSection(Text("Values")) {
                        meaningRow(.temperature(current: heat * Self.nozzleTarget, target: Self.nozzleTarget),
                                   detail: Text(verbatim: "\(conditions.temperature(heat * Self.nozzleTarget)) / \(conditions.temperature(Self.nozzleTarget))")) {
                            Slider(value: $heat, in: 0...1) { Text("Nozzle temperature") }
                                .accessibilityIdentifier("foundations.symbols.heat")
                        }
                        meaningRow(.fan(speed: fanSpeed), detail: Text(fanSpeed, format: .percent.precision(.fractionLength(0)))) {
                            Slider(value: $fanSpeed, in: 0...1) { Text("Fan speed") }
                                .accessibilityIdentifier("foundations.symbols.fan")
                        }
                        meaningRow(.filament(color: Samples.filaments[filament].color, name: Samples.filaments[filament].name),
                                   detail: Text(verbatim: "\(Samples.filaments[filament].material) · \(Samples.filaments[filament].name)")) {
                            Picker("Filament", selection: $filament) {
                                ForEach(Array(Samples.filaments.enumerated()), id: \.offset) { index, spool in
                                    Label {
                                        Text(verbatim: spool.name)
                                    } icon: {
                                        Image(ForgeSymbol.spool).symbolRenderingMode(.palette).foregroundStyle(.secondary, spool.color)
                                    }
                                    .tag(index)
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityIdentifier("foundations.symbols.filament")
                        }
                        meaningRow(.progress(progress), detail: Text(progress, format: .percent.precision(.fractionLength(0))), last: true) {
                            Slider(value: $progress, in: 0...1) { Text("Print progress") }
                                .accessibilityIdentifier("foundations.symbols.progress")
                        }
                    }
                    languageSection(Text("Create")) {
                        ForEach(Array(SymbolMeaning.CreateTool.allCases.enumerated()), id: \.element) { index, tool in
                            meaningRow(.create(tool), last: index == SymbolMeaning.CreateTool.allCases.count - 1) {
                                Button("Use", systemImage: "hand.tap") { beat += 1 }
                                    .labelStyle(.iconOnly)
                                    .buttonStyle(.bordered)
                                    .accessibilityLabel(Text("Use \(tool.title)"))
                            }
                        }
                    }
                }
            }
        }

        private func languageSection(_ title: Text, @ViewBuilder rows: () -> some View) -> some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                title.textRole(.header).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                    .padding(.horizontal, Tokens.Spacing.l)
                VStack(spacing: 0) { rows() }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        private func meaningRow(_ meaning: SymbolMeaning, detail: Text? = nil, last: Bool = false) -> some View {
            meaningRow(meaning, detail: detail, last: last) { EmptyView() }
        }

        private func meaningRow(_ meaning: SymbolMeaning, detail: Text? = nil, last: Bool = false,
                                @ViewBuilder control: () -> some View) -> some View {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                : AnyLayout(HStackLayout(spacing: Tokens.Spacing.l))
            return VStack(spacing: 0) {
                layout {
                    MeaningSymbol(meaning, trigger: beat)
                        .font(.title)
                        .frame(minWidth: Tokens.Size.hitTarget * 1.2, minHeight: Tokens.Size.hitTarget)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        HStack(spacing: Tokens.Spacing.s) {
                            Text(meaning.title).font(.headline)
                            if let detail { detail.font(.subheadline).monospacedDigit().foregroundStyle(.secondary) }
                        }
                        Text(verbatim: meaning.glyph.name).font(.caption.monospaced()).foregroundStyle(.secondary)
                        Text("\(meaning.behavior.motionDescription) · Reduce Motion: \(meaning.behavior.reducedDescription)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    control()
                        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : Tokens.Size.hitTarget * 4.5)
                }
                .padding(.vertical, Tokens.Spacing.s)
                if !last { Divider() }
            }
        }

        // MARK: Rendering modes

        private static let modeSymbols = ["printer.fill.and.paper.fill", "exclamationmark.triangle.fill", "thermometer.sun.fill",
                                          "externaldrive.fill.badge.checkmark", "cloud.sun.rain.fill"]
        private static let ourModeSymbols: [ForgeSymbol] = [.spool, .hotEnd, .scan, .enclosure]

        private var renderingModes: some View {
            Block(Text("Rendering modes"),
                  note: Text("Monochrome and hierarchical for actions; palette, multicolor and gradient where color is meaning (rule 36). Ours take every mode like Apple's: the last four rows.")) {
                ScrollView(.horizontal) {
                    Grid(horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.m) {
                        GridRow {
                            ForEach(SymbolLook.allCases) { mode in
                                Text(mode.name).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }
                        }
                        ForEach(Self.modeSymbols, id: \.self) { name in
                            GridRow {
                                ForEach(SymbolLook.allCases) { mode in
                                    Image(systemName: name).symbolLook(mode)
                                }
                            }
                            .font(.largeTitle)
                        }
                        Divider().gridCellUnsizedAxes(.horizontal)
                        ForEach(Self.ourModeSymbols) { symbol in
                            GridRow {
                                ForEach(SymbolLook.allCases) { mode in
                                    Image(symbol).symbolLook(mode)
                                }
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
            Block(Text("Variable values"),
                  note: Text("A value from 0 to 1 lights a symbol's layers in turn, or draws them (Draw). Ours light up too: the bed's heat waves and the layers, bottom up.")) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    HStack(spacing: Tokens.Spacing.xl) {
                        ForEach(["thermometer.variable", "wifi", "speaker.wave.3.fill", "cellularbars", "chart.bar.fill"], id: \.self) { name in
                            Image(systemName: name, variableValue: level)
                        }
                        Divider().frame(maxHeight: Tokens.Size.hitTarget)
                        Image(ForgeSymbol.bed, variableValue: level)
                        Image(ForgeSymbol.layers, variableValue: level)
                    }
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                    .symbolVariableValueMode(drawsValue ? .draw : .color)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Symbols at \(level.formatted(.percent.precision(.fractionLength(0))))"))
                    Slider(value: $level, in: 0...1) { Text("Value") }
                        .accessibilityIdentifier("foundations.symbols.value")
                    Picker("Mode", selection: $drawsValue) {
                        Text("Color").tag(false)
                        Text("Draw").tag(true)
                    }
                    .tabsPickerStyle()
                    if drawsValue {
                        Text("Draw needs a symbol drawn with Draw guide points. Ours have none yet, so they light by color; add the points in the SF Symbols app (forge design/icons/README.md).")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        // MARK: Combinations

        private var combinations: some View {
            Block(Text("Combinations"),
                  note: Text("Apple's badged symbols first, a status stacked on an object where no symbol has it, and symbols inside icon tiles and buttons.")) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    combinationRow(Text("Badges")) {
                        Image(systemName: "bell.badge.fill")
                            .symbolRenderingMode(.palette).foregroundStyle(Color(Tokens.Color.Printer.error), .secondary)
                        Image(systemName: "folder.badge.plus").symbolRenderingMode(.hierarchical).foregroundStyle(.tint)
                        Image(systemName: "externaldrive.badge.checkmark")
                            .symbolRenderingMode(.palette).foregroundStyle(.secondary, Color(Tokens.Color.Printer.done))
                        Image(systemName: "person.crop.circle.badge.exclamationmark").symbolRenderingMode(.multicolor)
                        Image(systemName: "printer.fill.and.paper.fill").symbolRenderingMode(.hierarchical).foregroundStyle(.tint)
                    }
                    combinationRow(Text("Stacked")) {
                        ForEach([PrinterStateBadge.State.printing, .done, .error], id: \.self) { state in
                            Image(ForgeSymbol.printHead)
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.secondary)
                                .overlay(alignment: .bottomTrailing) {
                                    MeaningSymbol(.printerState(state), trigger: beat)
                                        .font(.body.weight(.bold))
                                        .padding(Tokens.Spacing.xxs)
                                        .background(Backdrop.groupedSurface, in: .circle)
                                        .offset(x: Tokens.Spacing.xs, y: Tokens.Spacing.xs)
                                }
                                .accessibilityElement(children: .combine)
                        }
                        Image(ForgeSymbol.spool)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.secondary, Samples.filaments[filament].color)
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, Color(Tokens.Color.Printer.paused))
                                    .font(.body.weight(.bold))
                                    .offset(x: Tokens.Spacing.xs, y: Tokens.Spacing.xs)
                            }
                            .accessibilityLabel(Text("Filament running low"))
                    }
                    combinationRow(Text("Icon tiles")) {
                        IconTile(systemImage: "printer.fill", color: .blue)
                        IconTile(image: Image(ForgeSymbol.spool), color: .orange)
                        IconTile(image: Image(ForgeSymbol.hotEnd), color: .red)
                        IconTile(image: Image(ForgeSymbol.bedMesh), color: .teal)
                        IconTile(image: Image(ForgeSymbol.scan), color: .pink)
                        IconTile(systemImage: "sparkles", color: .purple)
                    }
                    combinationRow(Text("Buttons")) {
                        Button {} label: { Label("Bed Mesh", forgeSymbol: .bedMesh) }
                            .buttonStyle(.bordered)
                        Button {} label: { Label("Z Offset", forgeSymbol: .zOffset) }
                            .buttonStyle(.glass)
                        Button {} label: { Label("Load Filament", forgeSymbol: .filament) }
                            .buttonStyle(.borderedProminent)
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        private func combinationRow(_ title: Text, @ViewBuilder content: () -> some View) -> some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                title.font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                FlowLayout(spacing: Tokens.Spacing.l) { content() }
                    .font(.largeTitle)
            }
        }

        // MARK: Rule 36

        private var fullColorOrFlat: some View {
            Block(Text("Full color for what a thing is, flat for what you do"),
                  note: Text("Rule 36. Things with an identity get full-color tiles or multicolor symbols: printers, connectors, materials, sources, settings sections. Actions and generic objects stay flat in one color. One screen uses both.")) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Tokens.Spacing.l) {
                        identities
                        actions
                    }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                        identities
                        actions
                    }
                }
            }
        }

        private var identities: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Label("Things: full color", systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                VStack(spacing: 0) {
                    identityRow(IconTile(systemImage: "printer.fill", color: .blue), Text(verbatim: Samples.printers[0].name),
                                detail: Text(verbatim: Samples.printers[0].connector))
                    Divider().padding(.leading, Tokens.Size.hitTarget + Tokens.Spacing.m)
                    identityRow(IconTile(image: Image(ForgeSymbol.spool), color: .orange), Text("Filament"),
                                detail: Text("\(Samples.filaments.count) spools"))
                    Divider().padding(.leading, Tokens.Size.hitTarget + Tokens.Spacing.m)
                    identityRow(IconTile(systemImage: "cable.connector", color: .indigo), Text("Connectors"), detail: Text("Moonraker"))
                    Divider().padding(.leading, Tokens.Size.hitTarget + Tokens.Spacing.m)
                    identityRow(IconTile(systemImage: "safari.fill", color: .teal), Text("Discover"), detail: Text("4 sources"))
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private func identityRow(_ tile: IconTile, _ title: Text, detail: Text) -> some View {
            HStack(spacing: Tokens.Spacing.m) {
                tile
                title
                Spacer(minLength: Tokens.Spacing.s)
                detail.foregroundStyle(.secondary)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .frame(minHeight: Tokens.Size.hitTarget)
            .padding(.vertical, Tokens.Spacing.xs)
            .accessibilityElement(children: .combine)
        }

        private var actions: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Label("Actions: flat", systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    GlassEffectContainer {
                        HStack(spacing: Tokens.Spacing.s) {
                            ForEach([("Share", "square.and.arrow.up"), ("Add", "plus"), ("Sort", "arrow.up.arrow.down"),
                                     ("Edit", "pencil"), ("More", "ellipsis")], id: \.1) { name, symbol in
                                Button(LocalizedStringKey(name), systemImage: symbol) {}
                                    .labelStyle(.iconOnly)
                                    .buttonStyle(.glass)
                            }
                        }
                    }
                    Divider()
                    Label("Not this: a colored tile on an action", systemImage: "xmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(spacing: Tokens.Spacing.s) {
                        IconTile(systemImage: "square.and.arrow.up", color: .green, size: .small)
                        IconTile(systemImage: "plus", color: .blue, size: .small)
                        IconTile(systemImage: "pencil", color: .orange, size: .small)
                    }
                    .opacity(0.6)
                    .accessibilityHidden(true)
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        // MARK: Ours

        private var customSymbols: some View {
            Block(Text("Our custom symbols"),
                  note: Text("Drawn from scratch in Apple's custom-symbol template, never modified from Apple's (rule 37), in forge design/icons/. Each has nine weights and three scales and takes every rendering mode and effect. The kit.custom-symbols entry shows them in tiles and buttons.")) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Tokens.Spacing.m) { symbolPickers }
                        VStack(alignment: .leading, spacing: Tokens.Spacing.s) { symbolPickers }
                    }
                    CustomSymbolGrid(weight: weight.weight, scale: scale.scale, look: look)
                        .animation(motion.resolve(.forge()), value: weight)
                    Divider()
                    Text("Beside Apple's").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    FlowLayout(spacing: Tokens.Spacing.l) {
                        ForEach(SymbolPairs.all, id: \.ours) { pair in
                            HStack(spacing: Tokens.Spacing.s) {
                                Image(systemName: pair.apple)
                                Image(pair.ours)
                            }
                            .font(.title.weight(weight.weight))
                            .imageScale(scale.scale)
                            .symbolLook(look)
                            .padding(Tokens.Spacing.s)
                            .background(.fill.quaternary, in: .rect(cornerRadius: Tokens.Radius.m))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("Apple's \(pair.apple) beside our \(pair.ours.title)"))
                        }
                    }
                    Divider()
                    HStack(spacing: Tokens.Spacing.l) {
                        Image(ForgeSymbol.thingforge)
                            .font(.largeTitle.weight(weight.weight))
                            .imageScale(.large)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text("The Thingforge glyph").font(.headline)
                            Text("Flat in one color, for the Settings header, About, What's New and empty states. It's the brand, so it isn't licensed with the rest (the kit.thingforge-glyph entry).")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    SymbolLoadCheck()
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }

        @ViewBuilder private var symbolPickers: some View {
            Picker("Weight", selection: $weight) {
                ForEach(SymbolWeight.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("foundations.symbols.weight")
            Picker("Rendering", selection: $look) {
                ForEach(SymbolLook.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("foundations.symbols.look")
            Picker("Scale", selection: $scale) {
                ForEach(SymbolScale.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }
    }
}

// MARK: - Variants

/// Apple's symbol variants, applied with `symbolVariant`, on symbols that have every one.
private struct VariantsBlock: View {
    private static let symbols = ["play", "lock", "heart", "star"]
    private static let variants: [(LocalizedStringResource, SymbolVariants)] = [
        ("Outline", .none), ("Fill", .fill), ("Slash", .slash), ("Circle", .circle), ("Square", .square), ("Rectangle", .rectangle),
    ]

    var body: some View {
        FoundationsView.Block(Text("Variants"),
                              note: Text("One name, many forms: symbolVariant picks the fill, slash or enclosure, and the environment passes it down, so a tab bar fills its symbols without naming them.")) {
            ScrollView(.horizontal) {
                Grid(horizontalSpacing: Tokens.Spacing.xl, verticalSpacing: Tokens.Spacing.m) {
                    GridRow {
                        ForEach(Self.variants.indices, id: \.self) { index in
                            Text(Self.variants[index].0).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(Self.symbols, id: \.self) { name in
                        GridRow {
                            ForEach(Self.variants.indices, id: \.self) { index in
                                Image(systemName: name).symbolVariant(Self.variants[index].1)
                            }
                        }
                        .font(.title)
                        .foregroundStyle(.tint)
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .scrollIndicators(.hidden)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
    }
}

// MARK: - Effects

/// Every SF Symbol effect, each beside the version Thingforge shows with Reduce Motion on.
private struct EffectsBlock: View {
    let beat: Int

    var body: some View {
        FoundationsView.Block(Text("Symbol effects"),
                              note: Text("Apple's effects, played at the Gallery's motion speed. Beside each, its Reduce Motion version: nothing moves on its own, and a change fades (rule 39).")) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Tokens.Size.hitTarget * 6), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                ForEach(SymbolEffectDemo.allCases) { EffectCard(effect: $0, beat: beat) }
            }
        }
    }
}

private enum SymbolEffectDemo: String, CaseIterable, Identifiable {
    case bounce, pulse, breathe, wiggle, rotate, replace, appear, drawOn, variableColor, scale

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .bounce: "Bounce"
        case .pulse: "Pulse"
        case .breathe: "Breathe"
        case .wiggle: "Wiggle"
        case .rotate: "Rotate"
        case .replace: "Replace"
        case .appear: "Appear & Disappear"
        case .drawOn: "Draw On & Off"
        case .variableColor: "Variable Color"
        case .scale: "Scale"
        }
    }

    var symbol: String {
        switch self {
        case .bounce: "bell"
        case .pulse: "antenna.radiowaves.left.and.right"
        case .breathe: "printer.fill"
        case .wiggle: "exclamationmark.triangle"
        case .rotate: "fan"
        case .replace: "play.fill"
        case .appear: "checkmark.circle.fill"
        case .drawOn: "signature"
        case .variableColor: "wifi"
        case .scale: "cube.fill"
        }
    }

    var use: LocalizedStringResource {
        switch self {
        case .bounce: "Something arrived or was used: a notification, a Create tool."
        case .pulse: "Waiting on something: connecting to a printer."
        case .breathe: "Something ongoing: a print running."
        case .wiggle: "Look here, once: an error arrived."
        case .rotate: "Spinning parts: the fan, at its speed."
        case .replace: "One state becomes another: play to pause."
        case .appear: "A symbol arriving or leaving on its own."
        case .drawOn: "A moment worth drawing: a print done."
        case .variableColor: "Working through steps: heating, searching."
        case .scale: "Emphasis while held or selected."
        }
    }

    /// Effects that run until stopped; the rest play once.
    var runs: Bool { [.pulse, .breathe, .rotate, .variableColor].contains(self) }
}

private struct EffectCard: View {
    let effect: SymbolEffectDemo
    let beat: Int
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var taps = 0
    @State private var running = true

    private var plays: Bool { !motion.reduced && motion.speed > 0 && !isSnapshot }
    private var trigger: Int { beat + taps }
    private var options: SymbolEffectOptions { motion.speed == 1 ? .default : .speed(max(motion.speed, 0.01)) }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack {
                Text(effect.name).font(.headline)
                Spacer()
                if effect.runs {
                    Button(running ? "Stop" : "Play", systemImage: running ? "stop.fill" : "play.fill") { running.toggle() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.bordered)
                        .disabled(!plays)
                } else {
                    Button("Play", systemImage: "play.fill") { taps += 1 }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.bordered)
                        .disabled(!plays && effect != .replace && effect != .appear && effect != .drawOn)
                }
            }
            HStack(spacing: Tokens.Spacing.l) {
                column(Text("Motion")) { moving }
                Divider().frame(maxHeight: Tokens.Size.hitTarget * 1.5)
                column(Text("Reduce Motion")) { reduced }
            }
            Text(effect.use).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityIdentifier("foundations.symbols.effect.\(effect.id)")
    }

    private func column(_ title: Text, @ViewBuilder _ symbol: () -> some View) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            symbol()
                .font(.largeTitle)
                .foregroundStyle(.tint)
                .frame(minWidth: Tokens.Size.hitTarget * 1.5, minHeight: Tokens.Size.hitTarget * 1.2)
            title.font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// The flip a one-time change toggles, for effects that go back and forth.
    private var flipped: Bool { !trigger.isMultiple(of: 2) }

    @ViewBuilder private var moving: some View {
        let image = Image(systemName: effect.symbol)
        switch effect {
        case .bounce: image.symbolEffect(.bounce, options: options, value: plays ? trigger : 0)
        case .pulse: image.symbolEffect(.pulse, options: options.repeat(.continuous), isActive: plays && running)
        case .breathe: image.symbolEffect(.breathe, options: options.repeat(.continuous), isActive: plays && running)
        case .wiggle: image.symbolEffect(.wiggle, options: options, value: plays ? trigger : 0)
        case .rotate: image.symbolEffect(.rotate, options: options.repeat(.continuous), isActive: plays && running)
        case .replace:
            Image(systemName: flipped ? "pause.fill" : "play.fill")
                .contentTransition(plays ? .symbolEffect(.replace, options: options) : .opacity)
                .animation(motion.resolve(.forge()), value: flipped)
        case .appear: image.symbolEffect(.disappear, options: options, isActive: plays && flipped)
            .opacity(!plays && flipped ? 0 : 1)
        case .drawOn: image.symbolEffect(.drawOff, options: options, isActive: plays && flipped)
            .opacity(!plays && flipped ? 0 : 1)
        case .variableColor:
            image.symbolEffect(.variableColor.iterative.reversing, options: options.repeat(.continuous), isActive: plays && running)
        case .scale: image.symbolEffect(.scale.up, options: options, isActive: plays && flipped)
        }
    }

    /// What Thingforge shows instead: still, or a fade for a change of symbol.
    @ViewBuilder private var reduced: some View {
        switch effect {
        case .replace:
            Image(systemName: flipped ? "pause.fill" : "play.fill")
                .contentTransition(.opacity)
                .animation(.forge(duration: Tokens.Motion.Duration.quick), value: flipped)
        case .appear, .drawOn:
            Image(systemName: effect.symbol)
                .opacity(flipped ? 0 : 1)
                .animation(.forge(duration: Tokens.Motion.Duration.quick), value: flipped)
        default:
            Image(systemName: effect.symbol)
        }
    }
}
