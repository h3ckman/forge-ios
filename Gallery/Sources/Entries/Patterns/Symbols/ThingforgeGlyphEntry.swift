// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension SymbolEntries {
    static let thingforgeGlyph = GalleryEntry(
        id: "kit.thingforge-glyph", name: "Thingforge Glyph",
        summary: "The anvil and spark as a flat one-color symbol, where the app speaks for itself: Settings, About, What's New, empty states.",
        group: .feedbackAndTeaching, layer: .component, status: .needsReview,
        variants: [Variant("settings", "Settings Header"), Variant("about", "About"), Variant("whats-new", "What's New"),
                   Variant("empty", "Empty State")],
        states: [.full, .empty],
        controls: [.textLength, .choice("color", "Color", ["Accent", "Secondary", "Primary"]),
                   .toggle("spark", "Spark in the accent", false)],
        rules: [34, 35, 36, 37, 41],
        builtFrom: ["Image(ForgeSymbol.thingforge)", ".symbolRenderingMode(.monochrome)", ".symbolRenderingMode(.palette)",
                    "Form", "Section", "ContentUnavailableView", "LabeledContent", ".symbolEffect(.bounce)"],
        usedIn: ["Settings (the header)", "About", "What's New", "Empty Projects, Library and Printer pages"],
        whenToUse: "Where Thingforge itself is speaking: the top of Settings, About and its version, the What's New header, an empty state that's the app's first word to someone.",
        whenNotToUse: "As an app icon (that's the full-color icon with its glow), as a button, or decorating content that's the person's own. Never recolored per complexion or redrawn: it's the brand, all rights reserved.",
        motion: "It appears with the page and holds still; on What's New it bounces once as the sheet arrives. With Reduce Motion it just appears.",
        snippet: """
        Image(ForgeSymbol.thingforge)
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.tint)
            .font(.largeTitle)

        ContentUnavailableView {
            Label { Text("No Projects Yet") } icon: { Image(ForgeSymbol.thingforge) }
        } description: {
            Text("Models you download, scan or make in Create land here.")
        }
        """,
        stage: .inline(minHeight: 360),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ThingforgeGlyphStage(context: context)
    }
}

private struct ThingforgeGlyphStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var arrived = 0

    var body: some View {
        Group {
            switch context.variant {
            case "about": about
            case "whats-new": whatsNew
            case "empty": empty
            default: settings
            }
        }
        .frame(maxWidth: 560)
        .accessibilityIdentifier(context.id("glyph"))
    }

    /// The glyph, flat in one color, or with its spark in the accent and the anvil in the
    /// label color (palette: the template draws the spark as its own layer).
    private func glyph(_ font: Font) -> some View {
        Group {
            if context.flag("spark") {
                Image(ForgeSymbol.thingforge)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.primary, .tint)
            } else {
                Image(ForgeSymbol.thingforge)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(color)
            }
        }
        .font(font)
        .accessibilityHidden(true)
    }

    private var color: AnyShapeStyle {
        switch context.choice("color") {
        case "Secondary": AnyShapeStyle(.secondary)
        case "Primary": AnyShapeStyle(.primary)
        default: AnyShapeStyle(.tint)
        }
    }

    // MARK: Settings header: the app's name and version above its settings

    private var settings: some View {
        Form {
            Section {
                VStack(spacing: Tokens.Spacing.s) {
                    glyph(.largeTitle).imageScale(.large)
                    Text(verbatim: "Thingforge").font(.title2.weight(.bold))
                    Text(context.text("Version 1.2 (48)", long: "Version 1.2 (48), up to date")).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.s)
                .accessibilityElement(children: .combine)
                .listRowBackground(Color.clear)
            }
            Section {
                LabeledContent {
                    Text(context.text("\(context.printers.count) printers"))
                } label: {
                    Label { Text(context.text("Printers")) } icon: { IconTile(systemImage: "printer.fill", color: .blue, size: .small) }
                }
                LabeledContent {
                    Text(context.text(context.filaments.first?.name ?? "None"))
                } label: {
                    Label { Text(context.text("Filament")) } icon: { IconTile(image: Image(ForgeSymbol.spool), color: .orange, size: .small) }
                }
                LabeledContent {
                    Text(context.text("On device"))
                } label: {
                    Label { Text(context.text("AI")) } icon: { IconTile(systemImage: "sparkles", color: .purple, size: .small) }
                }
            }
        }
        .scrollDisabled(true)
        .frame(minHeight: Tokens.Size.hitTarget * 8)
    }

    // MARK: About: the glyph, the name, what it is and where it comes from

    private var about: some View {
        VStack(spacing: Tokens.Spacing.l) {
            glyph(.system(.largeTitle)).imageScale(.large)
            VStack(spacing: Tokens.Spacing.xs) {
                Text(verbatim: "Thingforge").font(.largeTitle.weight(.bold))
                Text(context.text("Version 1.2 (48)")).font(.subheadline).foregroundStyle(.secondary)
            }
            Text(context.text("Find, make and print things, from your phone.",
                              long: "Find models, scan and make your own parts, slice them on your phone and send them to your printer."))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            VStack(spacing: Tokens.Spacing.s) {
                Button {} label: { Label(context.text("Licenses"), systemImage: "doc.text") }
                Button {} label: { Label(context.text("Source Code"), systemImage: "chevron.left.forwardslash.chevron.right") }
                Button {} label: { Label(context.text("Acknowledgments"), systemImage: "heart") }
            }
            .buttonStyle(.bordered)
            Text(context.text("Made with care, for makers.")).font(.footnote).foregroundStyle(.tertiary)
        }
        .padding(Tokens.Spacing.l)
    }

    // MARK: What's New: the header that tops the sheet

    private var whatsNew: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                glyph(.largeTitle)
                    .imageScale(.large)
                    .symbolEffect(.bounce, options: .nonRepeating, value: arrived)
                Text(context.text("What's New in Thingforge")).font(.largeTitle.weight(.bold))
                Text(context.text("Version 1.2")).font(.title3).foregroundStyle(.secondary)
            }
            if context.state != .empty {
                feature(.layers, .orange, title: "Live Layers", detail: "Watch a print climb, layer by layer, from the Lock Screen.")
                feature(.bedMesh, .teal, title: "Bed Mesh", detail: "See your bed's high and low spots after every probe.")
                feature(.spool, .yellow, title: "Spools in Color", detail: "Every filament shows in its real color.")
            }
        }
        .padding(Tokens.Spacing.l)
        .task {
            guard !isSnapshot, !isThumbnail, !motion.reduced, motion.speed > 0 else { return }
            try? await Task.sleep(for: .seconds(motion.duration(Tokens.Motion.Duration.slow)))
            arrived += 1
        }
    }

    private func feature(_ symbol: ForgeSymbol, _ color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.m) {
            IconTile(image: Image(symbol), color: color)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(title)).font(.headline)
                Text(context.text(detail)).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Empty state: the app's first word

    private var empty: some View {
        ContentUnavailableView {
            Label {
                Text(context.text("No Projects Yet"))
            } icon: {
                glyph(.largeTitle)
            }
        } description: {
            Text(context.text("Models you download, scan or make in Create land here.",
                              long: "Models you download from Discover, scan with the camera or make in Create land here, each in its own project."))
        } actions: {
            if context.state != .empty {
                Button {} label: { Label(context.text("Browse Discover"), systemImage: "safari") }
                    .buttonStyle(.borderedProminent)
                Button {} label: { Label(context.text("Make Something"), systemImage: "wand.and.stars") }
                    .buttonStyle(.bordered)
            }
        }
    }
}
