// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import ForgeUI
import SwiftUI

// The printing placeholder: Thingforge's loading animation for collections and tables.

extension KitEntries {
    static let printingPlaceholder = GalleryEntry(
        id: "kit.printing-placeholder", name: "Printing Placeholder",
        summary: "While a collection or table loads, each item's place prints itself in, layer by layer.",
        group: .feedbackAndTeaching, layer: .component,
        variants: [Variant("card", "Card"), Variant("row", "Row"), Variant("grid", "Grid"), Variant("chart", "Chart")],
        states: [.loading, .full],
        controls: [.choice("speed", "Speed", ["Environment", "Slow", "1×", "2×"]), .count("layers", "Layers", 2...40, initial: 12)],
        rules: [47, 22, 39, 40],
        builtFrom: ["PrintingPlaceholder(in:layers:progress:)", ".printingPlaceholder(isLoading:in:layers:progress:)",
                    ".redacted(reason: .placeholder) (custom: its shapes keep each item's place)",
                    "Canvas (custom: draws those shapes as printed layers)",
                    "TimelineView(.animation) (custom: lays the layers down from the bottom, at the motion policy's speed)",
                    "@Environment(\\.forgeMotion)", "RowsCard"],
        usedIn: ["Gallery: Browse's cards and rows while their pictures draw", "Gallery: Search results",
                 "Gallery: a whole-screen entry's stage"],
        whenToUse: "Our own loading look, beside Apple's defaults (rule 47): Apple's `redacted(reason: .placeholder)`, `ProgressView` and `ContentUnavailableView` come first (see Content States). Printing in is custom: it draws `redacted`'s place-keeping placeholder as layers printing from the bottom, so a collection, list or table, or chart that loads many items at once keeps its layout and the wait reads as Thingforge's own. Put it on the item with sample content laid out, or use PrintingPlaceholder for an image or tile with no shape yet.",
        whenNotToUse: "One thing loading in place, such as a button's action or a sheet's single value (a spinner in place, rule 22); progress with a number to show (ProgressView with its value); anything over 0.5 s that blocks the screen (say what's happening).",
        motion: "The layers print from the bottom, each laid in alternating directions behind a small steel hot end; the newest glow ember and cool to steel. At the top the print holds, then starts again; the content fades in when it arrives. It plays at the motion policy's speed. With Reduce Motion, or a speed of 0, it's the system's still placeholder, and the content appears at once.",
        snippet: """
        ModelCard(model: model ?? .sample)
            .printingPlaceholder(isLoading: model == nil, in: .rect(cornerRadius: Tokens.Radius.l))

        // An image or tile with no shape of its own yet:
        if let image { image } else { PrintingPlaceholder(in: .rect(cornerRadius: Tokens.Radius.m)) }
        """,
        stage: .inline(minHeight: 340)
    ) { context in
        PrintingPlaceholderStage(context: context)
    }
}

private struct PrintingPlaceholderStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @State private var reloading = false

    private var loading: Bool { context.state == .loading || reloading }
    private var layers: Int { context.count("layers") }
    /// Cards and snapshots show the print part-way, the same every time.
    private var progress: Double? { isThumbnail || isSnapshot ? 0.6 : nil }

    private var policy: MotionPolicy {
        switch context.choice("speed") {
        case "Slow": MotionPolicy(speed: MotionPolicy.slowSpeed, reduced: motion.reduced)
        case "1×": MotionPolicy(speed: 1, reduced: motion.reduced)
        case "2×": MotionPolicy(speed: 2, reduced: motion.reduced)
        default: motion
        }
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            switch context.variant {
            case "row": rows
            case "grid": grid
            case "chart": chart
            default: card
            }
            if context.state == .full {
                Button("Load Again", systemImage: "arrow.clockwise") { reloading = true }
                    .actionButton(.secondary)
                    .disabled(reloading)
                    .accessibilityIdentifier(context.id("reload"))
            }
        }
        .frame(maxWidth: 420)
        .environment(\.forgeMotion, policy)
        .task(id: reloading) {
            guard reloading else { return }
            try? await Task.sleep(for: .seconds(max(1.2, policy.duration(2.4))))
            reloading = false
        }
    }

    // MARK: Variants

    private var card: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            RoundedRectangle(cornerRadius: Tokens.Radius.m)
                .fill(LinearGradient(colors: [.orange, .red], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay { Image(systemName: "cube.fill").font(.largeTitle).foregroundStyle(.white) }
                .aspectRatio(4 / 3, contentMode: .fit)
            Text(context.text("Calibration cube", long: "Calibration cube with engraved axis letters")).font(.headline)
            Text(context.text("20 mm · PLA · 42 min")).font(.subheadline).foregroundStyle(.secondary)
        }
        .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
        .frame(width: 240)
        .printingPlaceholder(isLoading: loading, in: .rect(cornerRadius: Tokens.Radius.l), layers: layers, progress: progress)
        .accessibilityIdentifier(context.id("card"))
    }

    private static let printers: [(name: String, status: String, symbol: String, value: String)] = [
        ("Ender 3 Pro", "Printing tower.3mf", "printer.fill", "42%"),
        ("Voron 2.4", "Ready", "printer", "—"),
        ("Prusa MK4", "Heating", "flame", "180°"),
        ("Bambu P1S", "Paused", "pause.circle", "73%"),
    ]

    private var rows: some View {
        RowsCard {
            ForEach(Self.printers, id: \.name) { printer in
                LabeledContent {
                    Text(verbatim: printer.value).monospacedDigit()
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.name)).font(.headline)
                            Text(context.text(printer.status)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: printer.symbol)
                            .font(.title3)
                            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                            .background(.tint.opacity(0.15), in: .rect(cornerRadius: Tokens.Radius.m))
                    }
                }
                .printingPlaceholder(isLoading: loading, in: .rect, layers: layers, progress: progress)
                // Two lines beside a 44 pt tile: taller than a card row, so it keeps an inset
                // from the dividers.
                .padding(.vertical, Tokens.Spacing.xs)
            }
        }
        .accessibilityIdentifier(context.id("rows"))
    }

    private static let tiles: [(symbol: String, color: Color)] = [
        ("cube.fill", .orange), ("gearshape.fill", .blue), ("hexagon.fill", .green),
        ("cylinder.fill", .purple), ("pyramid.fill", .pink), ("shield.fill", .teal),
    ]

    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.s), count: 3), spacing: Tokens.Spacing.s) {
            ForEach(Self.tiles.indices, id: \.self) { index in
                ZStack {
                    if loading {
                        PrintingPlaceholder(in: .rect(cornerRadius: Tokens.Radius.m), layers: layers, progress: progress)
                            .transition(.opacity)
                    } else {
                        RoundedRectangle(cornerRadius: Tokens.Radius.m)
                            .fill(Self.tiles[index].color.gradient)
                            .overlay { Image(systemName: Self.tiles[index].symbol).font(.title).foregroundStyle(.white) }
                            .transition(.opacity)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
            }
        }
        .paced(.forge(), value: loading)
        .accessibilityIdentifier(context.id("grid"))
    }

    private static let hours: [(day: String, hours: Double)] = [
        ("Mon", 3.5), ("Tue", 6), ("Wed", 1.5), ("Thu", 8), ("Fri", 4.5), ("Sat", 9), ("Sun", 2),
    ]

    private var chart: some View {
        GroupBox {
            Chart(Self.hours, id: \.day) { day in
                BarMark(x: .value("Day", day.day), y: .value("Hours", day.hours))
            }
            .frame(height: 180)
        } label: {
            Text(context.text("Print hours this week"))
        }
        .groupBoxStyle(.card(spacing: Tokens.Spacing.s, padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l))
        .printingPlaceholder(isLoading: loading, in: .rect(cornerRadius: Tokens.Radius.l), layers: layers, progress: progress)
        .accessibilityIdentifier(context.id("chart"))
    }
}
