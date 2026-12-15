// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The kit's collection pieces: icon tiles, preview cards and their marks, section headers,
// shelves and the flow layout.

extension KitEntries {
    static let iconTile = GalleryEntry(
        id: "kit.icon-tile", name: "Icon Tile",
        summary: "A white symbol on a coloured square, for things with an identity.",
        group: .listsAndRows, layer: .component,
        variants: [Variant("rows", "In Rows"), Variant("sizes", "Sizes"), Variant("identities", "Colours")],
        states: [.full],
        controls: [.textLength, .choice("size", "Size", ["Small", "Regular", "Large"], initial: "Regular")],
        rules: [35, 36, 42, 44],
        builtFrom: ["Image(systemName:)", ".symbolRenderingMode(.monochrome)", "Color.gradient", "@ScaledMetric"],
        usedIn: ["Gallery: Browse (group headers)", "Gallery: What's New", "Settings", "What's New"],
        whenToUse: "Rows and headers for things that are something: a printer, a connector, a material, a source, a settings section (rule 36).",
        whenNotToUse: "Actions and generic objects (share, add, sort, close): those take a flat symbol in one colour.",
        motion: "None of its own; it moves with the row it's in.",
        snippet: "IconTile(systemImage: \"printer.fill\", color: .blue)",
        stage: .inline(minHeight: 260)
    ) { context in
        IconTileStage(context: context)
    }

    static let previewCard = GalleryEntry(
        id: "kit.preview-card", name: "Preview Card",
        summary: "A solid card with a live, scaled-down preview, a name, one line and its marks.",
        group: .collectionsAndCards, layer: .component, status: .draft,
        variants: [Variant("model", "Model"), Variant("live", "Live Control"), Variant("grid", "In a Grid"),
                   Variant("marks", "Card Marks")],
        states: [.full, .loading],
        controls: [.textLength, .toggle("marks", "Show marks", true),
                   .choice("backdrop", "Preview backdrop", ["Grouped", "Photo", "Dark Photo", "Busy Texture"], initial: "Photo")],
        rules: [33, 34, 42, 22],
        builtFrom: ["PreviewCard", "CardMarks", "CardMark", "ScaledPreview", "ConcentricRectangle", ".containerShape"],
        usedIn: ["Gallery: Browse", "Gallery: Search", "Discover", "Library"],
        whenToUse: "A grid or shelf of things you open, where seeing the thing itself helps you choose: entries, models, projects.",
        whenNotToUse: "Dense lists, settings, or anything without a picture worth showing: use a List row.",
        motion: "The card doesn't move on its own; opening it zooms into its page (the zoom transition wrapper).",
        snippet: """
        PreviewCard(title: Text(model.name), summary: Text(model.author),
                    marks: [CardMark(id: "license", title: Text("CC BY"), systemImage: "c.circle")]) {
            ModelPreview(model)
        }
        """,
        stage: .inline(minHeight: 360)
    ) { context in
        PreviewCardStage(context: context)
    }

    static let sectionHeader = GalleryEntry(
        id: "kit.section-header", name: "Section Header",
        summary: "A section's title, with a count and a trailing action such as See All.",
        group: .collectionsAndCards, layer: .component,
        variants: [Variant("see-all", "See All"), Variant("title", "Title Only"), Variant("count", "With Count"),
                   Variant("menu", "With Menu")],
        states: [.full],
        controls: [.textLength],
        rules: [35, 43, 44],
        builtFrom: ["SectionHeader", "Text.font(.title3)", ".accessibilityAddTraits(.isHeader)"],
        usedIn: ["Gallery: Browse (groups)", "Discover", "Library"],
        whenToUse: "Above a shelf or grid on a scrolling page, where a section needs a name and a way to see all of it.",
        whenNotToUse: "Inside a List or Form: use the system's Section header.",
        motion: "None of its own.",
        snippet: """
        SectionHeader(Text("Recent prints"), count: 31) {
            Button("See All") { … }
        }
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        SectionHeaderStage(context: context)
    }

    static let shelf = GalleryEntry(
        id: "kit.shelf", name: "Shelf",
        summary: "A row of cards that scrolls sideways and pages card by card.",
        group: .collectionsAndCards, layer: .component, status: .draft,
        variants: [Variant("under-header", "Under a Header"), Variant("two", "Two Columns"), Variant("three", "Three Columns")],
        states: [.full, .empty, .loading],
        controls: [.textLength, .items],
        rules: [3, 22, 38, 44],
        builtFrom: ["ScrollView(.horizontal)", "LazyHStack", ".containerRelativeFrame(.horizontal, count:spacing:)",
                    ".scrollTargetBehavior(.viewAligned)", ".scrollTransition"],
        usedIn: ["Gallery: Browse (pinned and recent)", "Discover", "Library (recent)"],
        whenToUse: "A sample of a bigger collection on a page of sections: a few cards with See All to the rest.",
        whenNotToUse: "The whole collection, or anything you need to compare: use a grid or a list.",
        motion: "Cards ease in scale and opacity as they scroll in and out (scrollTransition). With Reduce Motion they stay still.",
        snippet: """
        Shelf(models, columns: 2) { model in
            ModelCard(model)
        }
        """,
        stage: .inline(minHeight: 320)
    ) { context in
        ShelfStage(context: context)
    }

    static let flowLayout = GalleryEntry(
        id: "kit.flow-layout", name: "Flow Layout",
        summary: "Lays chips out in rows that wrap, like words in a paragraph.",
        group: .collectionsAndCards, layer: .component,
        variants: [Variant("materials", "Filter Chips"), Variant("tags", "Tags"), Variant("filament", "Filament")],
        states: [.full, .disabled],
        controls: [.textLength, .count("chips", "Chips", 1...30, initial: 9),
                   .choice("spacing", "Spacing", ["XS", "S", "M", "L"], initial: "S")],
        rules: [3, 44, 42],
        builtFrom: ["Layout", "FlowLayout(spacing:lineSpacing:)", "Toggle.toggleStyle(.button)"],
        usedIn: ["Discover (filters)", "Model page (tags)"],
        whenToUse: "A short, open set of chips or tags whose number and length vary: filters, tags, materials.",
        whenNotToUse: "A choice of one from a few: use a Picker. Long lists of options: use a List.",
        motion: "Chips reflow into place when the set changes.",
        snippet: """
        FlowLayout {
            ForEach(materials) { material in
                Toggle(material.name, isOn: $selected[material]).toggleStyle(.button)
            }
        }
        """,
        stage: .inline(minHeight: 240)
    ) { context in
        FlowLayoutStage(context: context)
    }
}

// MARK: - Icon tile

private struct Identity {
    let title: String
    let systemImage: String
    let color: Color

    static let all: [Identity] = [
        Identity(title: "Printers", systemImage: "printer.fill", color: .blue),
        Identity(title: "Connectors", systemImage: "cable.connector", color: .indigo),
        Identity(title: "Filament", systemImage: "circle.circle.fill", color: .orange),
        Identity(title: "Discover", systemImage: "safari.fill", color: .teal),
        Identity(title: "Captures", systemImage: "camera.viewfinder", color: .pink),
        Identity(title: "AI", systemImage: "sparkles", color: .purple),
        Identity(title: "Notifications", systemImage: "bell.badge.fill", color: .red),
        Identity(title: "Privacy", systemImage: "hand.raised.fill", color: .blue),
        Identity(title: "Storage", systemImage: "externaldrive.fill", color: .gray),
        Identity(title: "Measure", systemImage: "ruler.fill", color: .yellow),
        Identity(title: "Generate", systemImage: "wand.and.stars", color: .mint),
        Identity(title: "Settings", systemImage: "gearshape.fill", color: .gray),
    ]
}

private struct IconTileStage: View {
    let context: EntryContext

    private var size: IconTile.Size {
        switch context.choice("size") {
        case "Small": .small
        case "Large": .large
        default: .regular
        }
    }

    var body: some View {
        switch context.variant {
        case "sizes":
            HStack(alignment: .bottom, spacing: Tokens.Spacing.xl) {
                sized(.small, "Small")
                sized(.regular, "Regular")
                sized(.large, "Large")
            }
        case "identities":
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.l) {
                ForEach(Identity.all, id: \.title) { identity in
                    VStack(spacing: Tokens.Spacing.xs) {
                        IconTile(systemImage: identity.systemImage, color: identity.color, size: size)
                        Text(context.text(identity.title)).font(.caption).multilineTextAlignment(.center)
                    }
                }
            }
        default:
            VStack(spacing: 0) {
                ForEach(Array(Identity.all.prefix(4).enumerated()), id: \.offset) { index, identity in
                    if index > 0 { Divider().padding(.leading, Tokens.Spacing.l) }
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: identity.systemImage, color: identity.color, size: size)
                        Text(context.text(identity.title))
                        Spacer(minLength: Tokens.Spacing.s)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.s)
                    .frame(minHeight: Tokens.Size.hitTarget)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, Tokens.Spacing.xs)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            .frame(maxWidth: 480)
        }
    }

    private func sized(_ size: IconTile.Size, _ name: LocalizedStringResource) -> some View {
        VStack(spacing: Tokens.Spacing.s) {
            IconTile(systemImage: "printer.fill", color: .blue, size: size)
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Preview card

private struct PreviewCardStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "marks": marks
            case "grid":
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Tokens.Spacing.m, alignment: .top)],
                          spacing: Tokens.Spacing.m) {
                    ForEach(Samples.models.prefix(4)) { card(for: $0) }
                }
            case "live": liveCard.frame(maxWidth: 260)
            default: card(for: Samples.models[0]).frame(maxWidth: 260)
            }
        }
        .redacted(reason: context.state == .loading ? .placeholder : [])
    }

    private var backdrop: BackdropKind {
        switch context.choice("backdrop") {
        case "Grouped": .grouped
        case "Dark Photo": .darkPhoto
        case "Busy Texture": .busyTexture
        default: .photo
        }
    }

    private func modelMarks(_ model: Samples.Model) -> [CardMark] {
        guard context.flag("marks") else { return [] }
        return [CardMark(id: "material", title: Text(verbatim: model.material), systemImage: "circle.circle"),
                CardMark(id: "license", title: Text(verbatim: model.license), systemImage: "c.circle", tone: .accent)]
    }

    private func card(for model: Samples.Model) -> some View {
        PreviewCard(title: Text(context.text(model.name)),
                    summary: Text(context.text("\(model.author) · \(model.minutes) min")),
                    marks: modelMarks(model), canvas: CGSize(width: 360, height: 270)) {
            ZStack {
                Backdrop(backdrop)
                Image(systemName: model.systemImage)
                    .resizable()
                    .scaledToFit()
                    .padding(Tokens.Spacing.xxxl * 1.5)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(model.color)
                    .shadow(radius: Tokens.Spacing.s)
            }
        }
        .accessibilityIdentifier(context.id("card.\(model.id)"))
    }

    /// A card whose preview is a native control, as the Gallery's own cards are.
    private var liveCard: some View {
        PreviewCard(title: Text(context.text("Toggle")), summary: Text(context.text("Turns one setting on or off, at once.")),
                    marks: context.flag("marks")
                        ? [CardMark(id: "layer", title: Text("Native"), systemImage: "apple.logo"),
                           CardMark(id: "snapshots", title: Text("Snapshots"), systemImage: "camera.on.rectangle", tone: .positive)]
                        : []) {
            ZStack {
                Backdrop(backdrop)
                Toggle(isOn: .constant(true)) { Text(context.text("Notifications")) }
                    .padding(Tokens.Spacing.xxxl)
            }
        }
        .accessibilityIdentifier(context.id("card.live"))
    }

    private var marks: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            CardMarks([CardMark(id: "neutral", title: Text("Component"), systemImage: "square.on.square")])
            CardMarks([CardMark(id: "accent", title: Text(verbatim: "CC BY 4.0"), systemImage: "c.circle", tone: .accent)])
            CardMarks([CardMark(id: "positive", title: Text("Snapshots"), systemImage: "camera.on.rectangle", tone: .positive)])
            CardMarks([CardMark(id: "caution", title: Text("Draft"), systemImage: "pencil.and.scribble", tone: .caution)])
            CardMarks([CardMark(id: "a", title: Text("Native"), systemImage: "apple.logo"),
                       CardMark(id: "b", title: Text("Needs review"), systemImage: "eye.trianglebadge.exclamationmark", tone: .caution),
                       CardMark(id: "c", title: Text("Snapshots"), systemImage: "camera.on.rectangle", tone: .positive)])
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

// MARK: - Section header

private struct SectionHeaderStage: View {
    let context: EntryContext
    @State private var sort = "Recent"

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            header
            HStack(spacing: Tokens.Spacing.m) {
                ForEach(Samples.models.prefix(3)) { model in
                    KitEntries.ModelArt(model: model)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                }
            }
        }
        .frame(maxWidth: 520)
    }

    @ViewBuilder private var header: some View {
        let title = Text(context.text("Recent prints", long: "Recently finished prints on every printer"))
        switch context.variant {
        case "title":
            SectionHeader(title)
        case "count":
            SectionHeader(title, count: 31)
        case "menu":
            SectionHeader(title, count: 31) {
                Menu {
                    Picker("Sort", selection: $sort) {
                        Text("Recent").tag("Recent")
                        Text("Name").tag("Name")
                        Text("Printer").tag("Printer")
                    }
                } label: {
                    Label("Sort", systemImage: "arrow.up.arrow.down")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                }
                .accessibilityIdentifier(context.id("sort"))
            }
        default:
            SectionHeader(title, count: 31) {
                Button("See All") {}
                    .accessibilityIdentifier(context.id("see-all"))
            }
        }
    }
}

// MARK: - Shelf

private struct ShelfStage: View {
    let context: EntryContext

    private struct Item: Identifiable {
        let id: Int
        let model: Samples.Model
    }

    private var items: [Item] {
        let count = context.state == .empty ? 0 : max(context.itemCount, 0)
        return (0..<count).map { Item(id: $0, model: Samples.models[$0 % Samples.models.count]) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if context.variant == "under-header" {
                SectionHeader(Text(context.text("New in Discover", long: "New and noteworthy models in Discover")),
                              count: items.count) {
                    Button("See All") {}
                }
                .padding(.horizontal, Tokens.Spacing.l)
            }
            if items.isEmpty {
                ContentUnavailableView {
                    Label(context.text("No Models Yet"), systemImage: "cube")
                } description: {
                    Text(context.text("Models you open from Discover show up here."))
                }
            } else {
                Shelf(items, columns: context.variant == "three" ? 3 : 2) { item in
                    card(item.model)
                }
                .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
                .redacted(reason: context.state == .loading ? .placeholder : [])
                .accessibilityIdentifier(context.id("shelf"))
            }
        }
        .padding(.horizontal, -Tokens.Spacing.l)
    }

    private func card(_ model: Samples.Model) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            KitEntries.ModelArt(model: model)
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(ConcentricRectangle())
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name)).font(.headline).lineLimit(1)
                Text(verbatim: model.license).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(Tokens.Spacing.s)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
    }
}

// MARK: - Flow layout

private struct FlowLayoutStage: View {
    let context: EntryContext
    @State private var selected: Set<Int> = [0, 2]

    private static let materials = ["PLA", "PETG", "ABS", "ASA", "TPU", "Nylon", "PC", "PLA Silk", "PVA", "HIPS",
                                    "PLA-CF", "PETG-CF", "PP", "Wood PLA", "Glow PLA"]
    private static let tags = ["calibration", "functional", "gridfinity", "articulated", "print in place", "no supports",
                               "vase mode", "multi-colour", "desk organiser", "cable management", "toys", "replacement part",
                               "household", "workshop", "garden", "kitchen"]

    private var spacing: CGFloat {
        switch context.choice("spacing") {
        case "XS": Tokens.Spacing.xs
        case "M": Tokens.Spacing.m
        case "L": Tokens.Spacing.l
        default: Tokens.Spacing.s
        }
    }

    var body: some View {
        FlowLayout(spacing: spacing, lineSpacing: spacing) {
            ForEach(0..<context.count("chips"), id: \.self) { index in
                chip(index)
            }
        }
        .frame(maxWidth: 520)
        .disabled(context.state == .disabled)
        .paced(value: context.count("chips"))
    }

    @ViewBuilder private func chip(_ index: Int) -> some View {
        switch context.variant {
        case "tags":
            Text(context.text(Self.tags[index % Self.tags.count]))
                .font(.subheadline)
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.xs)
                .background(Backdrop.groupedSurface, in: .capsule)
        case "filament":
            let filament = Samples.filaments[index % Samples.filaments.count]
            Label {
                Text(context.text(filament.name))
            } icon: {
                Image(systemName: "circle.fill").foregroundStyle(filament.color)
            }
            .font(.subheadline)
            .padding(.horizontal, Tokens.Spacing.m)
            .padding(.vertical, Tokens.Spacing.xs)
            .background(Backdrop.groupedSurface, in: .capsule)
        default:
            Toggle(context.text(Self.materials[index % Self.materials.count]), isOn: Binding(
                get: { selected.contains(index) },
                set: { if $0 { selected.insert(index) } else { selected.remove(index) } }))
                .toggleStyle(.button)
                .buttonBorderShape(.capsule)
                .accessibilityIdentifier(context.id("chip.\(index)"))
        }
    }
}
