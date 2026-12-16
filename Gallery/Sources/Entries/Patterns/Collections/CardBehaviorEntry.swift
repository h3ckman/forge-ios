// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// How cards behave: a context menu with a preview, zooming into a page, and pinning.

extension CollectionPatternEntries {
    static let cardBehavior = GalleryEntry(
        id: "kit.card-behavior", name: "Card Behavior",
        summary: "Touch and hold for a preview and menu, tap to zoom into the page, and pin cards to the top.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("pin", "Pin and Zoom", note: "Touch and hold a card, then Pin: it moves to Pinned, marked with a pin."),
                   Variant("unpinned", "Nothing Pinned"),
                   Variant("page", "Zoomed In", note: "Opened on a card's page; Back shrinks it into its card.")],
        states: [.full],
        controls: [.textLength, .choice("items", "Items", ["0", "1", "3", "8", "50"], initial: "8")],
        rules: [19, 22, 27, 38, 39, 42, 43],
        builtFrom: [".contextMenu(menuItems:preview:)", "CardLink", ".zoomSource(id:in:)", ".zoomTransition(from:in:)",
                    ".pinnedMark(_:)", "ShelfSection", ".accessibilityAction(named:)", ".buttonStyle(.card)",
                    ".groupBoxStyle(.card)"],
        usedIn: ["Library", "Discover", "Printer (pinned printers)", "Gallery: Browse (Pinned)"],
        whenToUse: "Any card that opens something: touch and hold previews it bigger with its actions (destructive last, unavailable ones dimmed); a tap zooms it into its page, which shrinks back on the way out. Pin keeps a few cards at the top of their page.",
        whenNotToUse: "Not a context menu as the only way to an action: each item is also on the page or in select mode, and in VoiceOver's actions. Don't pin more than a shelf's worth; pinning isn't sorting.",
        motion: "Touch and hold lifts the card and dims the page into its preview (the system's); Pin moves the card into Pinned and pops the pin on; the page zooms out of the card. With Reduce Motion pins appear at once and the page cross-fades.",
        snippet: """
        CardLink(value: model, zoomIn: zoom) {
            ModelCard(…).pinnedMark(pins.contains(model.id))
        }
        .contextMenu {
            Button(isPinned ? "Unpin" : "Pin", systemImage: "pin") { pins.toggle(model.id) }
            Button("Delete", systemImage: "trash", role: .destructive) { … }
        } preview: {
            ModelPreview(model)
        }
        """,
        stage: .screen, branchesAtRegularWidth: true,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CardBehaviorStage(context: context)
    }
}

private struct CardBehaviorStage: View {
    let context: EntryContext
    @State private var pins: [String]
    @State private var path: [Samples.Model]
    @Namespace private var zoom
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(context: EntryContext) {
        self.context = context
        _pins = State(initialValue: context.variant == "unpinned" ? [] : ["tower", "bin"])
        _path = State(initialValue: context.variant == "page" ? Samples.models.filter { $0.id == "benchy" } : [])
    }

    private var models: [Samples.Model] { Array(Samples.models.prefix(context.itemCount)) }
    private var pinned: [Samples.Model] { pins.compactMap { id in models.first { $0.id == id } } }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if models.isEmpty {
                    ContentUnavailableView {
                        Label(context.text("No Models Yet"), systemImage: "cube")
                    } description: {
                        Text(context.text("Models you save show up here, and you can pin the ones you print most."))
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                            if pinned.isEmpty {
                                hint
                            } else {
                                ShelfSection(Text(context.text("Pinned")), count: pinned.count, pinned,
                                             columns: sizeClass == .regular ? 4 : 2, peeks: pinned.count > 2) { model in
                                    card(model)
                                }
                                .transition(.opacity)
                                .accessibilityIdentifier(context.id("pinned"))
                            }
                            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                                SectionHeader(Text(context.text("All models")), count: models.count)
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth(for: dynamicTypeSize)),
                                                             spacing: Tokens.Spacing.m, alignment: .top)],
                                          spacing: Tokens.Spacing.m) {
                                    ForEach(models) { card($0) }
                                }
                            }
                            .padding(.horizontal, Tokens.Spacing.l)
                        }
                        .padding(.vertical, Tokens.Spacing.l)
                    }
                    .paced(value: pins, moves: true)
                }
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle(context.text("Library"))
            .navigationDestination(for: Samples.Model.self) { model in
                CollectionModelPage(model: model, context: context)
                    .zoomTransition(from: model, in: zoom)
            }
        }
    }

    /// The inline hint shown while nothing is pinned: how to pin, and a button that does it.
    private var hint: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.m) {
            Image(systemName: "pin.fill").font(.title2).foregroundStyle(.tint).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(context.text("Keep favorites at the top")).font(.headline)
                Text(context.text("Touch and hold a model, then choose Pin."))
                    .font(.subheadline).foregroundStyle(.secondary)
                Button(context.text("Pin the First Model")) { pins.append(models[0].id) }
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, Tokens.Spacing.xxs)
                    .accessibilityIdentifier(context.id("pin-first"))
            }
            Spacer(minLength: 0)
        }
        .inCard()
        .padding(.horizontal, Tokens.Spacing.l)
    }

    private func card(_ model: Samples.Model) -> some View {
        let isPinned = pins.contains(model.id)
        return CardLink(value: model, zoomIn: zoom) {
            SampleCards.model(model, context).pinnedMark(isPinned)
        }
        .contextMenu {
            CollectionModelMenu(model: model, context: context, isPinned: isPinned, pin: { toggle(model) },
                                open: { path.append(model) })
        } preview: {
            CollectionModelPreview(model: model, context: context)
        }
        .accessibilityAction(named: Text(isPinned ? context.text("Unpin") : context.text("Pin"))) { toggle(model) }
        .accessibilityIdentifier(context.id("card.\(model.id)"))
    }

    private func toggle(_ model: Samples.Model) {
        if let index = pins.firstIndex(of: model.id) {
            pins.remove(at: index)
        } else {
            pins.append(model.id)
        }
    }
}
