// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Cards (starter pattern 19): the kinds, their sizes in iPhone and iPad grids, and their states.

extension CollectionPatternEntries {
    static let cards = GalleryEntry(
        id: "kit.cards", name: "Cards",
        summary: "Solid cards for each kind of thing: models, printers, stories, stats, actions, clips, rows and summaries.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("model", "Model"), Variant("printer", "Printer"), Variant("editorial", "Editorial"),
                   Variant("stat", "Stat"), Variant("action", "Action"), Variant("media", "Media"),
                   Variant("rows", "Rows"), Variant("summary", "Summary")],
        states: [.full, .loading, .error, .disabled],
        controls: [.textLength, .choice("size", "Size", CardSize.choices, initial: "Regular"),
                   .toggle("selected", "Selected"), .toggle("pinned", "Pinned")],
        rules: [12, 22, 33, 34, 36, 42, 44, 47],
        builtFrom: ["ModelCard", "PrinterCard", "EditorialCard", "StatTile", "ActionCard", "MediaCard", "RowsCard", "SummaryCard",
                    "GroupBox", ".groupBoxStyle(.card)", ".buttonStyle(.card)", ".cardSize(_:)", "LabeledContent",
                    ".labeledContentStyle(.cardRow)", ".cardState(_:)", ".pinnedMark(_:)", "ConcentricRectangle", "PrinterStateBadge",
                    "CardMarks", "Chart", "BarMark", "RuleMark", "SliceSummary", ".buttonStyle(.glass)", ".buttonStyle(.linkRow)",
                    ".accessibilityActions(_:)", "Button(role: .close)"],
        usedIn: ["Discover", "Library", "Printer", "Search", "Gallery: Browse"],
        whenToUse: "Things people pick by sight or check at a glance: a model by its picture, a printer by its camera and state, a story by its art, a number with its history. A rows card groups a few facts on a page that isn't a list; a summary card sums up a result with its actions.",
        whenNotToUse: "Long lists read by name, settings and anything people scan in a column: use List rows. Never glass for a content card (rule 33); the glass card is a separate, deliberate study. Not for a single action alone on a page: use a button.",
        motion: "Cards don't move on their own; loading prints them in layer by layer (rule 47), a pin pops in, and opening one zooms into its page. With Reduce Motion the print is the system's still placeholder and the pin appears at once.",
        snippet: """
        NavigationLink(value: model) {
            ModelCard(title: Text(model.name), source: Text(model.author),
                      fit: (.fits, printer: Text(printer.name)), marks: [license]) {
                ModelThumbnail(model)
            }
        }
        .buttonStyle(.card)
        .cardState(isLoading ? .loading : .normal)
        .pinnedMark(isPinned)

        RowsCard(Text("Temperatures"), systemImage: "thermometer.medium", color: .orange) {
            LabeledContent("Nozzle", value: nozzle, format: .measurement(width: .abbreviated))
        }
        """,
        stage: .inline(minHeight: 380),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CardKindsStage(context: context)
    }

    static let cardSizes = GalleryEntry(
        id: "kit.card-sizes", name: "Card Sizes",
        summary: "Compact, regular, large, wide and full bleed, and how they mix in iPhone and iPad grids.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("each", "Every Size"), Variant("iphone", "In an iPhone Grid", platforms: [.iPhone]),
                   Variant("ipad", "In an iPad Grid", platforms: [.iPad],
                           note: "Adaptive columns: as many regular cards as fit, large ones three across, wide ones two.")],
        states: [.full],
        controls: [.textLength, .choice("kind", "Kind", SampleCards.Kind.allCases.map(\.rawValue))],
        rules: [3, 13, 33, 35, 44],
        builtFrom: ["CardSize", ".cardSize(_:)", "CardSize.minimumWidth", "CardSize.minimumWidth(for:)", "LazyVGrid", "GridItem(.adaptive(minimum:))", "ViewThatFits",
                    "@Environment(\\.dynamicTypeSize)"],
        usedIn: ["Discover", "Library", "Search", "Printer (several printers)"],
        whenToUse: "Compact in dense grids and shelves of rows; regular for the main grid; large for a featured row; wide where one thing leads a section on iPad; full bleed for the top story or a printer's camera.",
        whenNotToUse: "Don't mix more than two sizes in one section, and never set a column count by device: grids take adaptive columns from the size's minimum width (rule 3). Full bleed only where the art carries the card; its words sit on a scrim, never on glass.",
        motion: "None of their own; grids reflow when the window resizes.",
        snippet: """
        @Environment(\\.dynamicTypeSize) private var dynamicTypeSize

        LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth(for: dynamicTypeSize)))]) {
            ForEach(models) { model in
                NavigationLink(value: model) { ModelCard(…) { … } }
                    .buttonStyle(.card)
            }
        }
        .cardSize(.regular)
        """,
        stage: .inline(minHeight: 560),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CardSizesStage(context: context)
    }

    static let cardStates = GalleryEntry(
        id: "kit.card-states", name: "Card States",
        summary: "Loading, selected, disabled, error, offline, pinned and long text, on any kind of card.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("loading", "Loading"), Variant("selected", "Selected"), Variant("disabled", "Disabled"),
                   Variant("error", "Error"), Variant("offline", "Offline"), Variant("pinned", "Pinned"),
                   Variant("long", "Long Text")],
        states: [.full],
        controls: [.choice("kind", "Kind", SampleCards.Kind.allCases.map(\.rawValue)),
                   .toggle("compare", "Beside a plain card", true)],
        rules: [12, 22, 39, 42, 44, 45, 47],
        builtFrom: [".cardState(_:message:retry:)", ".pinnedMark(_:)", ".selectionMark(isSelecting:isSelected:)",
                    ".printingPlaceholder(isLoading:in:)", ".saturation(_:)", ".accessibilityAddTraits(.isSelected)"],
        usedIn: ["Discover", "Library", "Printer", "Search"],
        whenToUse: "Every card shows each state that can happen to it: loading while its art arrives, selected in select mode, disabled when it can't be used now, an error with Retry, offline when its source can't be reached, pinned when it's kept at the top.",
        whenNotToUse: "Not color alone: each state carries a symbol or words (rule 42). Don't hide a card that failed to load; keep its place and say so.",
        motion: "Loading prints the card in and fades the content in where the print was; Retry prints it again. The pin and the selection check pop in. With Reduce Motion the print is still and the marks appear at once.",
        snippet: """
        NavigationLink(value: model) { ModelCard(…) }
            .buttonStyle(.card)
            .cardState(.error, retry: { await reload() })
        NavigationLink(value: printer) { PrinterCard(…) }
            .buttonStyle(.card)
            .cardState(isReachable ? .normal : .offline)
        """,
        stage: .inline(minHeight: 340),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CardStatesStage(context: context)
    }
}

// MARK: - Kinds

private struct CardKindsStage: View {
    let context: EntryContext
    @State private var actionDismissed = false
    @State private var playing = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var size: CardSize { CardSize(choice: context.choice("size")) }

    private var state: CardState {
        switch context.state {
        case .loading: .loading
        case .error: .error
        case .disabled: .disabled
        default: context.flag("selected") ? .selected : .normal
        }
    }

    var body: some View {
        card
            .accessibilityIdentifier(context.id(context.variant))
    }

    @ViewBuilder private var card: some View {
        switch context.variant {
        case "printer":
            let printer = context.printers.first ?? Samples.printers[0]
            decorated(SampleCards.opening(SampleCards.printer(printer, context, size: size))).frame(maxWidth: width(max(size.stageWidth, 260)))
        case "editorial":
            decorated(SampleCards.opening(SampleCards.editorial(Samples.editorialStories[0], context, size: size))).frame(maxWidth: width(max(size.stageWidth, 260)))
        case "stat":
            decorated(SampleCards.stat(context)).frame(maxWidth: width(340))
        case "action":
            Group {
                if actionDismissed {
                    Button(context.text("Show the Card Again"), systemImage: "arrow.uturn.backward") { actionDismissed = false }
                        .actionButton(.secondary)
                } else {
                    decorated(ActionCard(title: Text(context.text("Connect a printer", long: "Connect a printer to send prints and watch them")),
                                         message: Text(context.text("Send prints and watch them from here. Moonraker, OctoPrint, or export G-code with no printer at all.")),
                                         systemImage: "printer.fill", color: .blue,
                                         actionTitle: Text(context.text("Set Up a Printer")), actionImage: "plus",
                                         action: {}, dismiss: { actionDismissed = true }))
                }
            }
            .frame(maxWidth: width(360))
            .paced(value: actionDismissed)
        case "media":
            decorated(SampleCards.opening(SampleCards.media(Samples.models[1], context, size: size) { playing.toggle() }))
                .overlay(alignment: .bottom) {
                    if playing {
                        Label(context.text("Playing"), systemImage: "play.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, Tokens.Spacing.s)
                            .padding(.vertical, Tokens.Spacing.xs)
                            .background(Backdrop.groupedSurface, in: .capsule)
                            .offset(y: Tokens.Spacing.xl)
                    }
                }
                .frame(maxWidth: width(max(size.stageWidth, 280)))
        case "rows":
            decorated(SampleCards.rows(context.printers.first ?? Samples.printers[0], context)).frame(maxWidth: width(360))
        case "summary":
            decorated(SampleCards.summary(context)).frame(maxWidth: width(380))
        default:
            let pair = size == .compact || size == .regular
            // A pair stacks at the accessibility sizes, where each card takes twice the width.
            let stacks = dynamicTypeSize.isAccessibilitySize
            let layout = stacks ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.m))
                                : AnyLayout(HStackLayout(alignment: .top, spacing: Tokens.Spacing.m))
            layout {
                decorated(SampleCards.opening(SampleCards.model(Samples.models[0], context, size: size)))
                if pair { decorated(SampleCards.opening(SampleCards.model(Samples.models[7], context, size: size)), pinnable: false) }
            }
            .frame(maxWidth: pair && !stacks ? size.stageWidth * 2 + Tokens.Spacing.m : width(size.stageWidth))
        }
    }

    /// A card's stage width, doubled at the accessibility sizes as a card's column is
    /// (`CardSize.minimumWidth(for:)`), so its words don't truncate.
    private func width(_ points: CGFloat) -> CGFloat { points * (dynamicTypeSize.isAccessibilitySize ? 2 : 1) }

    private func decorated(_ card: some View, pinnable: Bool = true) -> some View {
        card
            .cardState(context.isOffline && context.variant != "printer" && state == .normal ? .offline : state,
                       retry: state == .error ? {} : nil)
            .pinnedMark(pinnable && context.flag("pinned") && state != .selected)
    }
}

// MARK: - Sizes

private struct CardSizesStage: View {
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var kind: SampleCards.Kind { SampleCards.Kind(rawValue: context.choice("kind")) ?? .model }

    var body: some View {
        switch context.variant {
        case "iphone": phoneGrid.frame(maxWidth: 400)
        case "ipad": padGrid.frame(maxWidth: 1000)
        default: everySize.frame(maxWidth: 460)
        }
    }

    private func card(_ index: Int, _ size: CardSize) -> some View {
        SampleCards.opening(SampleCards.card(kind, index: index, context, size: size))
    }

    private func grid(_ size: CardSize, count: Int, from start: Int = 0) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: size.minimumWidth(for: dynamicTypeSize)), spacing: Tokens.Spacing.m, alignment: .top)],
                  spacing: Tokens.Spacing.m) {
            ForEach(0..<count, id: \.self) { card(start + $0, size) }
        }
    }

    private func label(_ size: CardSize) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(size.name).font(.headline)
            Spacer()
            Text(context.text("from \(Int(size.minimumWidth(for: dynamicTypeSize))) pt")).font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var everySize: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            label(.compact)
            grid(.compact, count: 3)
            label(.regular)
            grid(.regular, count: 2, from: 3)
            label(.large)
            card(5, .large)
            label(.wide)
            card(6, .wide)
            label(.fullBleed)
            card(1, .fullBleed)
        }
    }

    /// A Discover-like feed at an iPhone's width: a full-bleed lead, a two-column grid, one
    /// wide card, then a dense compact grid.
    private var phoneGrid: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            card(0, .fullBleed)
            SectionHeader(Text(context.text("New this week")), count: 4)
            grid(.regular, count: 4, from: 1)
            card(5, .wide)
            SectionHeader(Text(context.text("Quick prints")), count: 6)
            grid(.compact, count: 6, from: 2)
        }
    }

    /// The same feed at an iPad's width: two full-bleed leads, more regular columns, a row of
    /// large cards and wide ones two across.
    private var padGrid: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.fullBleed.minimumWidth(for: dynamicTypeSize) * 1.4), spacing: Tokens.Spacing.m)],
                      spacing: Tokens.Spacing.m) {
                card(0, .fullBleed)
                card(1, .fullBleed)
            }
            SectionHeader(Text(context.text("New this week")), count: 6)
            grid(.regular, count: 6, from: 2)
            SectionHeader(Text(context.text("Featured")), count: 3)
            grid(.large, count: 3, from: 3)
            grid(.wide, count: 2, from: 4)
        }
    }
}

// MARK: - States

private struct CardStatesStage: View {
    let context: EntryContext
    @State private var retrying = false
    @State private var recovered = false
    @State private var pinned = true
    @Environment(\.forgeMotion) private var motion

    private var kind: SampleCards.Kind { SampleCards.Kind(rawValue: context.choice("kind")) ?? .model }

    private var size: CardSize { kind == .model || kind == .media ? .regular : .large }

    private var state: CardState {
        if retrying { return .loading }
        if recovered { return .normal }
        switch context.variant {
        case "loading": return .loading
        case "selected": return .selected
        case "disabled": return .disabled
        case "error": return .error
        case "offline": return .offline
        default: return .normal
        }
    }

    var body: some View {
        let compare = context.flag("compare")
        let onRetry: (() -> Void)? = context.variant == "error" ? { retry() } : nil
        let layout: AnyLayout = size == .regular
            ? AnyLayout(HStackLayout(alignment: .top, spacing: Tokens.Spacing.m))
            : AnyLayout(VStackLayout(spacing: Tokens.Spacing.m))
        VStack(spacing: Tokens.Spacing.m) {
            layout {
                if compare {
                    SampleCards.opening(SampleCards.card(kind, index: 0, context, size: size))
                        .overlay(alignment: .bottom) { caption(context.text("Plain")) }
                }
                SampleCards.opening(SampleCards.card(kind, index: 0, context, size: size, longName: context.variant == "long"))
                    .cardState(state, message: message, retry: onRetry)
                    .pinnedMark(context.variant == "pinned" && pinned)
                    .overlay(alignment: .bottom) { caption(context.text(stateName)) }
                    .accessibilityIdentifier(context.id("card"))
            }
            .padding(.bottom, Tokens.Spacing.xl)
            if context.variant == "pinned" {
                Button(pinned ? context.text("Unpin") : context.text("Pin"), systemImage: pinned ? "pin.slash" : "pin") {
                    pinned.toggle()
                }
                .actionButton(.secondary)
                .accessibilityIdentifier(context.id("pin"))
            }
            if context.variant == "error" && recovered {
                Button(context.text("Fail Again"), systemImage: "exclamationmark.triangle") { recovered = false }
                    .actionButton(.secondary)
            }
        }
        .frame(maxWidth: size == .regular ? size.stageWidth * 2 + Tokens.Spacing.m : size.stageWidth)
    }

    private var stateName: String {
        switch context.variant {
        case "loading": "Loading"
        case "selected": "Selected"
        case "disabled": "Disabled"
        case "error": "Error"
        case "offline": "Offline"
        case "pinned": "Pinned"
        default: "Long text"
        }
    }

    private var message: Text? {
        switch (context.variant, kind) {
        case ("error", .printer): Text(context.text("Couldn't reach the camera"))
        case ("error", _): Text(context.text("Couldn't load the picture"))
        case ("offline", .printer): Text(context.text("Not connected"))
        default: nil
        }
    }

    private func caption(_ words: String) -> some View {
        Text(words)
            .font(.caption)
            .foregroundStyle(.secondary)
            .offset(y: Tokens.Spacing.xl)
    }

    /// Retry prints the card in again for a moment, then shows it loaded.
    private func retry() {
        retrying = true
        Task {
            try? await Task.sleep(for: .seconds(motion.duration(Tokens.Motion.Duration.slow * 4)))
            retrying = false
            recovered = true
        }
    }
}
