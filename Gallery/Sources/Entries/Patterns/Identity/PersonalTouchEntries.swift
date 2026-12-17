// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Starter pattern 20: personal touches. A printer can wear a color, a symbol and a hero (our
// generated art or the person's photo), the way Home's rooms and Reminders' lists do. The color
// is a value saved with the printer, never theming: buttons and text keep the app's own colors.

private let touchRules = [32, 34, 36, 41, 42, 43, 44]

extension IdentityPatternEntries {
    static let identityEditor = GalleryEntry(
        id: "kit.identity-editor", name: "Identity Editor",
        summary: "Give a printer its own color, symbol and hero: a live preview, the name centered under it, presets, swatches and a glyph grid.",
        group: .formsAndInput, layer: .pattern, status: .needsReview,
        variants: [
            Variant("new", "New Printer", note: "The look follows the name as it's typed, until something is picked."),
            Variant("edit", "Edit Printer"),
            Variant("photo", "Your Photo", note: "PhotosPicker runs outside the app: nothing is asked for and no photo leaves the device."),
            Variant("plain", "Color Only"),
        ],
        states: [.full, .loading],
        controls: [.choice("detents", "Detents", ["Large", "Medium and Large"]), .textLength],
        rules: [8, 15, 16, 17, 21] + touchRules,
        builtFrom: ["PersonalTouchEditor", "TaskSheet", "Form", "TextField", "IdentityColorPicker", "IdentitySymbolPicker",
                    "IdentityPresetStrip", "IdentityHeroPicker", "PhotosPicker", "Picker(.segmented)", ".sensoryFeedback(.selection)",
                    ".symbolEffect(.bounce)"],
        usedIn: ["Printer setup's last step", "Printer settings › Look", "Library's projects (later)"],
        whenToUse: """
            Letting someone make a printer theirs: a color from twelve of iOS's own, a symbol from the grid, and a hero \
            of generated art or their own photo. Everything is optional: a new printer already has a look from its name.
            """,
        whenNotToUse: "Theming the app: the color never reaches buttons, text or the tint (rule 32). Not for things nobody names.",
        motion: """
            The sheet rises to its detent. The preview's hero and badge cross-fade as picks change, the symbol replaces \
            itself (symbol effect), Shuffle's die bounces, and each pick plays the selection haptic. With Reduce Motion the \
            sheet fades in and changes are instant; the haptics still play.
            """,
        snippet: """
        .sheet(isPresented: $editsLook) {
            TaskSheet(title: Text("Look"), hasChanges: draft != printer.touch, discardWords: words,
                      onConfirm: { printer.touch = draft; editsLook = false }) {
                PersonalTouchEditor(name: $name, touch: $draft, photo: $photo, followsName: $followsName,
                                    namePrompt: Text("Printer Name"))
            }
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        IdentityEditorStage(context: context)
    }

    static let identityPickers = GalleryEntry(
        id: "kit.identity-pickers", name: "Identity Pickers",
        summary: "The editor's parts on their own: swatches with a ring, a glyph grid, presets, and the hero's art, photo or color.",
        group: .menusAndPickers, layer: .component, status: .needsReview,
        variants: [Variant("colors", "Colors"),
                   Variant("palette", "Color Palette", note: "iOS's own palette picker in a menu: the system draws, selects and speaks it. Inline, iOS draws it as a segmented row without the colors, so a form row uses the grid."),
                   Variant("symbols", "Symbols"), Variant("presets", "Presets"), Variant("hero", "Hero Art")],
        states: [.full, .disabled],
        controls: [.choice("color", "Start color", IdentityColor.allCases.map(\.rawValue), initial: "teal")],
        rules: [20, 43] + touchRules,
        builtFrom: ["IdentityColorPicker", "IdentityColorPalette", "IdentitySymbolPicker", "IdentityPresetStrip", "IdentityHeroPicker",
                    "Picker(.palette)", "Button + ButtonStyle", ".buttonStyle(.tile(selected:))", "LazyVGrid",
                    ".accessibilityShowsLargeContentViewer", "PhotosPicker"],
        usedIn: ["Identity Editor", "Filament and collection looks (later)"],
        whenToUse: "Inside a form, where a thing's look is picked. Each piece reads its selection aloud and speaks the color's or symbol's name.",
        whenNotToUse: "A choice of a setting's value: use iOS's Picker. A color for anything but a thing's identity: use ColorPicker for free colors.",
        motion: "The ring and the filled glyph move to the new pick at once, with the selection haptic; Shuffle's die bounces. Reduce Motion keeps the haptic and drops the bounce.",
        snippet: """
        Section("Color") { IdentityColorPicker(selection: $touch.color) }
        Section("Symbol") { IdentitySymbolPicker(selection: $touch.symbol, color: touch.color) }
        Section("Hero") { IdentityHeroPicker(touch: $touch, photo: $photo) }
        """,
        stage: .fill(minHeight: 420), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        IdentityPickersStage(context: context)
    }

    static let identityInUse = GalleryEntry(
        id: "kit.identity-in-use", name: "Personal Touches in Use",
        summary: "Where a printer's look shows: cards wear the hero, rows and widgets the color, and the theme keeps its own.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("cards", "Cards"), Variant("rows", "Rows and Badges"),
                   Variant("glance", "Widgets and Live Activity", note: "The rows our widget and Live Activity draw; the system's frames are the native Glance entries."),
                   Variant("theme", "Beside the Theme", note: "The printer's color stays on the printer: the button, links and text keep the app's tint and iOS's colors.")],
        states: [.full, .loading, .empty],
        controls: [.toggle("art", "Hero art", true), .textLength],
        rules: [30] + touchRules,
        builtFrom: ["IdentityCard", "IdentityBadge", "IdentityDot", "PrinterStateBadge", ".contextMenu", "IdentityColorPalette", "LazyVGrid", "List", "ProgressView",
                    "RowsCard", "LabeledContent", "ContentUnavailableView", ".redacted(reason: .placeholder)"],
        usedIn: ["Printer tab with several printers", "Printer widget", "The print Live Activity", "Search results"],
        whenToUse: "Anywhere two printers could be confused: each wears its own color beside its name and state, so a glance tells them apart. Touch and hold a card to recolor it from iOS's own palette picker.",
        whenNotToUse: "As a state: printer states keep their own colors and symbols (rule 32), and the identity color never replaces them.",
        motion: "Cards print in while loading (rule 47) and swap to the real card with a fade; progress fills smoothly. With Reduce Motion they appear at once.",
        snippet: """
        IdentityCard(printer.touch, title: Text(printer.name), subtitle: Text(printer.model)) {
            PrinterStateBadge(printer.state)
        }
        """,
        stage: .inline(minHeight: 520), backdrop: .grouped, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        IdentityInUseStage(context: context)
    }

    static let identityHeroHeader = GalleryEntry(
        id: "kit.identity-hero-header", name: "Printer Page Hero",
        summary: "The printer's page opens on its hero under the navigation bar's glass; it stretches when pulled and settles into the page.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("art", "Generated Art"), Variant("photo", "Your Photo"), Variant("color", "Color Only"),
                   Variant("every", "Every Printer", note: "Swipe between the sample printers; each page wears its own look.")],
        states: [.full, .loading],
        controls: [.textLength, .toggle("edit", "Edit Look button", true)],
        rules: [7, 33, 39, 45] + touchRules,
        builtFrom: ["IdentityHeroHeader", ".backgroundExtensionEffect()", ".visualEffect", "NavigationStack", "ScrollView",
                    ".buttonStyle(.glass)", "ToolbarItemGroup(placement: .secondaryAction)", "PrinterStateBadge", "MetricChip", "RowsCard", "TabView(.page)"],
        usedIn: ["A printer's page", "A project's page (later)"],
        whenToUse: "The top of the page about one thing someone has named. The hero is content; glass sits only on the controls over it (rule 33).",
        whenNotToUse: "Lists and pages about many things, which stay plain. Never put the printer's name on the hero: it sits on the page's own background for contrast.",
        motion: """
            Pulling the page down stretches the hero from its bottom edge; scrolling up lets it drift at half speed under \
            the bar. With Reduce Motion it stretches (that follows the finger) but doesn't drift.
            """,
        snippet: """
        ScrollView {
            IdentityHeroHeader(printer.touch, photo: photo) {
                Button("Edit Look", systemImage: "paintbrush.pointed") { … }.buttonStyle(.glass)
            } below: {
                Text(printer.name).font(.largeTitle.bold())
                PrinterStateBadge(printer.state)
            }
            …
        }
        .ignoresSafeArea(edges: .top)
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        HeroHeaderStage(context: context)
    }

    static let identityFromName = GalleryEntry(
        id: "kit.identity-from-name", name: "Look from the Name",
        summary: "A printer nobody styled still gets a look: its name picks the color, symbol and art, the same on every device.",
        group: .formsAndInput, layer: .pattern, status: .needsReview,
        variants: [Variant("type", "Type a Name"), Variant("names", "Many Names")],
        states: [.full, .empty],
        controls: [.textLength],
        rules: touchRules,
        builtFrom: ["PersonalTouch.suggested(for:)", "IdentityHero", "IdentityBadge", "TextField", "LazyVGrid", ".paced(value:)"],
        usedIn: ["Adding a printer", "Printers found on the network"],
        whenToUse: "Every printer before anyone picks a look: the same name always gives the same look (a stable hash, not Swift's seeded one), so it never changes on its own.",
        whenNotToUse: "Once the person has picked something: their choice is saved and the name no longer leads.",
        motion: "Each letter typed cross-fades the preview to the name's new look. With Reduce Motion it changes at once.",
        snippet: "let touch = printer.savedTouch ?? .suggested(for: printer.name)",
        stage: .inline(minHeight: 420), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        FromNameStage(context: context)
    }
}

// MARK: - Editor

private struct IdentityEditorStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var editing = false
    @State private var name: String
    @State private var touch: PersonalTouch
    @State private var photo: Image?
    @State private var draftName = ""
    @State private var draft: PersonalTouch
    @State private var photoDraft = PhotoDraft()
    @State private var followsName = true
    @State private var saving = false

    init(context: EntryContext) {
        self.context = context
        let printer = Samples.printers[1]
        let start: (String, PersonalTouch) = switch context.variant {
        case "new": ("", .suggested(for: ""))
        case "photo": (printer.name, PersonalTouch(color: .red, symbol: "bolt.fill", hero: .photo))
        case "plain": (printer.name, PersonalTouch(color: .graphite, symbol: "printer.fill", hero: .color))
        default: (printer.name, Samples.touch(for: printer))
        }
        _name = State(initialValue: context.text(start.0))
        _touch = State(initialValue: start.1)
        _draft = State(initialValue: start.1)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    IdentityCard(touch, photo: photo, title: Text(name.isEmpty ? context.text("New Printer") : name),
                                 subtitle: Text(context.text("Voron 2.4 350 · Moonraker"))) {
                        PrinterStateBadge(.idle)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                Section {
                    Button { open() } label: {
                        Label(context.text("Edit Look…"), systemImage: "paintbrush.pointed")
                    }
                    .accessibilityIdentifier(context.id("open"))
                } footer: {
                    Text(context.text("The look is saved with this printer. Buttons and text keep the app's own colors."))
                }
            }
            .navigationTitle(context.text("Printer"))
        }
        .sheet(isPresented: $editing) {
            TaskSheet(title: Text(context.text("Look")), isValid: !draftName.trimmingCharacters(in: .whitespaces).isEmpty,
                      hasChanges: draft != touch || draftName != name || photoDraft.isEdited || context.variant == "new",
                      isSaving: saving || context.state == .loading,
                      discardWords: .init(question: Text(context.text("Discard this look?")), discard: Text(context.text("Discard")),
                                          keepEditing: Text(context.text("Keep Editing"))),
                      onConfirm: save) {
                PersonalTouchEditor(name: $draftName, touch: $draft, photo: $photoDraft.image, followsName: $followsName,
                                    namePrompt: Text(context.text("Printer Name")))
            }
            .presentationDetents(context.choice("detents") == "Medium and Large" ? [.medium, .large] : [.large])
        }
        .onAppear { if presentsOnAppear { open() } }
    }

    private func open() {
        draftName = name
        draft = touch
        photoDraft = PhotoDraft(image: photo)
        followsName = context.variant == "new"
        editing = true
    }

    private func save() {
        saving = true
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            name = draftName
            touch = draft
            photo = photoDraft.image
            saving = false
            editing = false
        }
    }
}

// MARK: - Pickers

private struct IdentityPickersStage: View {
    let context: EntryContext
    @State private var touch: PersonalTouch
    @State private var photo: Image?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(context: EntryContext) {
        self.context = context
        let color = IdentityColor(rawValue: context.choice("color")) ?? .teal
        _touch = State(initialValue: PersonalTouch(color: color, symbol: "printer.fill",
                                                   art: ArtRecipe(motif: .honeycomb, seed: 9, color: color)))
    }

    var body: some View {
        Form {
            Section {
                // At the accessibility sizes the badge, name and hero stack, so the name keeps
                // the row's width instead of a syllable per line.
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.m))
                    : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
                layout {
                    IdentityBadge(touch, size: .large)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(Samples.printers[2].name)).font(.headline)
                        Text(touch.color.name).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    IdentityHero(touch, photo: photo)
                        .frame(width: Tokens.Size.thumbnail * 2, height: Tokens.Size.thumbnail * 1.25)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                }
                .paced(value: touch)
            }
            Section {
                switch context.variant {
                case "symbols": IdentitySymbolPicker(selection: $touch.symbol, color: touch.color)
                case "presets":
                    IdentityPresetStrip(selection: $touch)
                        .listRowInsets(EdgeInsets(top: Tokens.Spacing.m, leading: 0, bottom: Tokens.Spacing.m, trailing: 0))
                        .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
                case "hero": IdentityHeroPicker(touch: $touch, photo: $photo)
                case "palette":
                    // In a menu, where iOS draws the palette as tinted swatches. Inline it draws
                    // one segmented row that drops the colors, so a form row uses the grid.
                    Menu {
                        IdentityColorPalette(Text(context.text("Color")), selection: $touch.identityColor)
                    } label: {
                        LabeledContent(context.text("Color")) {
                            Label {
                                Text(touch.identityColor.name).foregroundStyle(.secondary)
                            } icon: {
                                Image(systemName: "circle.fill").foregroundStyle(touch.color.color)
                            }
                        }
                    }
                    .accessibilityIdentifier(context.id("palette-menu"))
                default: IdentityColorPicker(selection: $touch.identityColor)
                }
            } header: {
                Text(context.text(header))
            }
        }
        .disabled(context.state == .disabled)
        .onChange(of: context.choice("color")) {
            if let color = IdentityColor(rawValue: context.choice("color")) { touch = touch.recolored(color) }
        }
        .formsStageHeight(context.variant == "hero" ? 640 : 480)
        .accessibilityIdentifier(context.id("form"))
    }

    private var header: String {
        switch context.variant {
        case "symbols": "Symbol"
        case "presets": "Presets"
        case "hero": "Hero"
        default: "Color"
        }
    }
}

private extension PersonalTouch {
    var identityColor: IdentityColor {
        get { color }
        set { self = recolored(newValue) }
    }
}

// MARK: - In use

private struct IdentityInUseStage: View {
    let context: EntryContext
    @ScaledMetric(relativeTo: .body) private var cardWidth = 168.0
    /// Colors changed from a card's context menu.
    @State private var recolored: [String: IdentityColor] = [:]

    private var printers: [Samples.Printer] { Array(context.printers.prefix(context.variant == "cards" ? 4 : 5)) }

    private func touch(_ printer: Samples.Printer) -> PersonalTouch {
        var touch = Samples.touch(for: printer)
        if let color = recolored[printer.id] { touch = touch.recolored(color) }
        return context.flag("art") ? touch : touch.withHero(.color)
    }

    var body: some View {
        Group {
            if context.state == .empty || printers.isEmpty {
                ContentUnavailableView(context.text("No Printers"), systemImage: "printer",
                                       description: Text(context.text("Each printer you add gets a color and art from its name.")))
            } else {
                switch context.variant {
                case "rows": rows
                case "glance": glance
                case "theme": theme
                default: cards
                }
            }
        }
        .redacted(reason: context.state == .loading ? .placeholder : [])
        .frame(maxWidth: 720)
        .accessibilityIdentifier(context.id("stage"))
    }

    private var cards: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
            ForEach(printers) { printer in
                IdentityCard(touch(printer), title: Text(context.text(printer.name, long: "\(printer.name) in the workshop")),
                             subtitle: Text(context.text(printer.model))) {
                    PrinterStateBadge(printer.badgeState)
                }
                .contextMenu {
                    IdentityColorPalette(Text(context.text("Color")), selection: Binding {
                        touch(printer).color
                    } set: { recolored[printer.id] = $0 })
                    Button(context.text("Edit Look…"), systemImage: "paintbrush.pointed") {}
                }
            }
        }
    }

    private var rows: some View {
        RowsCard {
            ForEach(printers) { printer in
                LabeledContent {
                    PrinterStateBadge(printer.badgeState)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.name)).font(.headline)
                            Text(context.text(printer.job ?? printer.model)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        IdentityBadge(touch(printer))
                    }
                }
                // Two lines beside a 40 pt badge: taller than a card row, so it keeps an inset
                // from the dividers.
                .padding(.vertical, Tokens.Spacing.xs)
            }
        }
    }

    /// The rows our widget and Live Activity draw: color dot, name, state and progress, so two
    /// printers printing at once never blur together.
    private var glance: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            ForEach(printers.filter { $0.state != .offline }.prefix(3)) { printer in
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    HStack(spacing: Tokens.Spacing.xs) {
                        IdentityDot(touch(printer).color)
                        Text(context.text(printer.name)).font(.subheadline.weight(.semibold))
                        Spacer()
                        Label(printer.badgeState.title, systemImage: printer.badgeState.systemImage)
                            .font(.caption)
                            .foregroundStyle(Color(printer.badgeState.color))
                    }
                    if printer.state == .printing || printer.state == .paused {
                        ProgressView(value: printer.progress)
                            .tint(touch(printer).color.color)
                            .accessibilityLabel(Text(context.text("\(printer.name) progress")))
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: 360)
        .background(.background.secondary, in: .rect(cornerRadius: Tokens.Radius.xl))
    }

    private var theme: some View {
        let printer = printers[0]
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            IdentityCard(touch(printer), title: Text(context.text(printer.name)), subtitle: Text(context.text(printer.model))) {
                PrinterStateBadge(printer.badgeState)
            }
            .frame(maxWidth: 360)
            HStack {
                Button(context.text("Print Again"), systemImage: "arrow.clockwise") {}
                    .actionButton(.primary)
                Button(context.text("Camera"), systemImage: "web.camera") {}
                    .actionButton(.secondary)
                Button(context.text("Help")) {}
                    .buttonStyle(.borderless)
            }
            Text(context.text("The printer wears orange; the button, the link and this text keep the app's tint and iOS's own colors."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Hero header

private struct HeroHeaderStage: View {
    let context: EntryContext

    var body: some View {
        if context.variant == "every" {
            TabView {
                ForEach(Samples.printers) { printer in
                    PrinterPage(context: context, printer: printer, touch: Samples.touch(for: printer), photo: nil)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .ignoresSafeArea()
        } else {
            let printer = Samples.printers[0]
            let base = Samples.touch(for: printer)
            let touch: PersonalTouch = switch context.variant {
            case "photo": base.withHero(.photo)
            case "color": base.withHero(.color)
            default: base
            }
            PrinterPage(context: context, printer: printer, touch: touch,
                        photo: context.variant == "photo" ? SamplePhoto.image() : nil)
                .id(context.variant)
        }
    }
}

/// The photo being edited. `Image` isn't `Equatable`, so the draft notes that it was changed,
/// which tells the sheet there's something to save or discard.
private struct PhotoDraft {
    var image: Image? { didSet { isEdited = true } }
    private(set) var isEdited = false

    init(image: Image? = nil) { self.image = image }
}

private struct PrinterPage: View {
    let context: EntryContext
    let printer: Samples.Printer
    @State var touch: PersonalTouch
    @State private var photo: Image?
    @State private var editing = false
    @State private var name = ""
    @State private var draft = PersonalTouch.suggested(for: "")
    @State private var photoDraft = PhotoDraft()
    @State private var followsName = false

    init(context: EntryContext, printer: Samples.Printer, touch: PersonalTouch, photo: Image?) {
        self.context = context
        self.printer = printer
        _touch = State(initialValue: touch)
        _photo = State(initialValue: photo)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    IdentityHeroHeader(touch, photo: photo) {
                        if context.flag("edit") {
                            Button(context.text("Edit Look"), systemImage: "paintbrush.pointed") { open() }
                                .buttonStyle(.glass)
                                .accessibilityIdentifier(context.id("edit"))
                        }
                    } below: {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                            Text(context.text(printer.name, long: "\(printer.name) in the workshop"))
                                .textRole(.title)
                                .font(.largeTitle.bold())
                            Text(context.text("\(printer.model) · \(printer.connector)"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            PrinterStateBadge(printer.badgeState)
                                .padding(.top, Tokens.Spacing.xxs)
                        }
                    }
                    MetricGrid {
                        MetricChip(Text(context.text("Nozzle")), value: Text(context.temperature(Double(printer.nozzle))),
                                   systemImage: "flame.fill", tint: HeatScale.color(at: Double(printer.nozzle) / 260))
                        MetricChip(Text(context.text("Bed")), value: Text(context.temperature(Double(printer.bed))),
                                   systemImage: "square.3.layers.3d.bottom.filled", tint: HeatScale.color(at: Double(printer.bed) / 110))
                        MetricChip(Text(context.text("Prints")), value: Text(context.number(128)), systemImage: "cube.fill",
                                   tint: Color.secondary)
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    // Rows at the page's margin, under the name and chips: a card's fill would
                    // vanish on the page and indent them.
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        SectionHeader(Text(context.text("Recent Prints")))
                        CardRows {
                            ForEach(Samples.prints.prefix(4)) { print in
                                LabeledContent {
                                    Text(context.date(print.date))
                                } label: {
                                    Label(context.text(print.model), systemImage: print.outcome == .done ? "checkmark.circle.fill" : "xmark.circle.fill")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.bottom, Tokens.Spacing.xxxl)
                }
                .redacted(reason: context.state == .loading ? .placeholder : [])
            }
            .ignoresSafeArea(edges: .top)
            .navigationTitle(context.text(printer.name))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .secondaryAction) {
                    Button(context.text("Edit Look…"), systemImage: "paintbrush.pointed") { open() }
                    Button(context.text("Printer Settings"), systemImage: "gearshape") {}
                }
            }
        }
        .sheet(isPresented: $editing) {
            TaskSheet(title: Text(context.text("Look")), hasChanges: draft != touch || photoDraft.isEdited,
                      discardWords: .init(question: Text(context.text("Discard this look?")), discard: Text(context.text("Discard")),
                                          keepEditing: Text(context.text("Keep Editing"))),
                      onConfirm: { touch = draft; photo = photoDraft.image; editing = false }) {
                PersonalTouchEditor(name: $name, touch: $draft, photo: $photoDraft.image, followsName: $followsName,
                                    namePrompt: Text(context.text("Printer Name")))
            }
        }
    }

    private func open() {
        name = context.text(printer.name)
        draft = touch
        photoDraft = PhotoDraft(image: photo)
        followsName = false
        editing = true
    }
}

// MARK: - From the name

private struct FromNameStage: View {
    let context: EntryContext
    @State private var name: String
    @ScaledMetric(relativeTo: .body) private var tile = 132.0

    init(context: EntryContext) {
        self.context = context
        _name = State(initialValue: context.state == .empty ? "" : context.text("Dragon Forge"))
    }

    var body: some View {
        Group {
            if context.variant == "names" {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                    ForEach(Samples.printerNames, id: \.self) { sample in
                        let touch = PersonalTouch.suggested(for: sample)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                            IdentityHero(touch)
                                .frame(height: tile * 0.6)
                                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                                .overlay(alignment: .bottomLeading) { IdentityBadge(touch, size: .small).padding(Tokens.Spacing.xs) }
                            Text(context.text(sample)).font(.subheadline.weight(.medium)).lineLimit(2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: 720)
            } else {
                let touch = PersonalTouch.suggested(for: name)
                VStack(spacing: Tokens.Spacing.l) {
                    IdentityHero(touch, label: Text(context.text("The look for \(name)")))
                        .frame(height: 180)
                        .frame(maxWidth: 480)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                        .overlay(alignment: .bottom) {
                            IdentityBadge(touch, size: .large)
                                .overlay { Circle().strokeBorder(.background, lineWidth: 4) }
                                .offset(y: Tokens.Spacing.xxl)
                        }
                        .padding(.bottom, Tokens.Spacing.xxl)
                        .paced(value: touch)
                    TextField(context.text("Printer Name"), text: $name)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 360)
                        .accessibilityIdentifier(context.id("name"))
                    Text(verbatim: [String(localized: touch.color.name), String(localized: PersonalTouch.symbolName(touch.symbol)),
                                    touch.art.map { String(localized: $0.motif.name) } ?? String(localized: "Color")].joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
