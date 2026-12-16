// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The glass card over imagery: the one card that's glass, studied on purpose.

extension CollectionPatternEntries {
    static let glassCard = GalleryEntry(
        id: "kit.glass-card", name: "Glass Card over Imagery",
        summary: "A card of Liquid Glass over a picture that is the page, such as a printer's camera.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("regular", "Regular"), Variant("clear", "Clear"), Variant("tinted", "Tinted"),
                   Variant("solid", "Solid", note: "What every style becomes with Reduce Transparency on.")],
        states: [.full, .loading],
        controls: [.textLength,
                   .choice("image", "Image behind", ["Photo", "Dark Photo", "Busy Texture", "Model Render", "Camera"]),
                   .choice("tint", "Tint", ["Theme", "Printer State", "Filament"]),
                   .toggle("dim", "Dim the image under it"),
                   .toggle("controls", "Controls on the card", true)],
        rules: [33, 41, 42, 45, 30, 32],
        builtFrom: ["GroupBox", "GroupBoxStyle", "GlassGroupBoxStyle", ".groupBoxStyle(.glass(_:))", "GlassGroupBoxStyle.solid", "Glass",
                    ".glassEffect(_:in:)", "Glass.regular", "Glass.clear", "Glass.tint(_:)",
                    "LiveMark",
                    "PrinterStateBadge", "ProgressView(value:)"],
        usedIn: ["Printer (the live camera)", "Model page (over its render)", "Capture"],
        whenToUse: "Only where a picture fills the page and the card is the controls and status that float over it: a print's status over its live camera, a model's facts over its render. Regular glass by default; clear over calm, darker imagery or with the image dimmed under it; tinted when the color means something, such as the printer's state.",
        whenNotToUse: "Never for content cards in a grid, list or shelf: content is solid (rule 33); this card is the deliberate exception, studied here. Not over busy imagery without dimming it, not glass on glass (its buttons are bordered, not glass), and never a tint that stands in for the accent (rule 32).",
        motion: "The card's glass refracts and shifts with what's behind it; the system morphs it when it changes size. Reduce Motion keeps it still; Reduce Transparency makes it solid, and Increase Contrast gives it an edge.",
        snippet: """
        ZStack(alignment: .bottom) {
            CameraView(printer)
            GroupBox {
                PrintStatus(printer)
            }
            .groupBoxStyle(.glass(.regular))
            .padding()
        }
        """,
        stage: .inline(minHeight: 460), backdrop: .photo,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        GlassCardStage(context: context)
    }
}

private struct GlassCardStage: View {
    let context: EntryContext
    @State private var paused = false
    @Environment(\.tintColor) private var tintColor

    private var style: GlassGroupBoxStyle {
        switch context.variant {
        case "clear": .glass(.clear)
        case "tinted": .glass(.regular.tint(tint.opacity(0.3)))
        case "solid": .solid
        default: .glass(.regular)
        }
    }

    private var printer: Samples.Printer { Samples.printers[0] }

    private var tint: Color {
        switch context.choice("tint") {
        case "Printer State": paused ? Color(Tokens.Color.Printer.paused) : Color(Tokens.Color.Printer.printing)
        case "Filament": Samples.filaments[0].color
        default: tintColor
        }
    }

    var body: some View {
        image
            .overlay {
                if context.flag("dim") { Color.black.opacity(0.3).accessibilityHidden(true) }
            }
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                if context.choice("image") == "Camera" { LiveMark().padding(Tokens.Spacing.l) }
            }
            .overlay(alignment: .bottom) {
                GroupBox { status }
                    .groupBoxStyle(style)
                    .padding(Tokens.Spacing.m)
                    .accessibilityIdentifier(context.id("card"))
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .frame(maxWidth: 400)
    }

    @ViewBuilder private var image: some View {
        switch context.choice("image") {
        case "Dark Photo": Backdrop(.darkPhoto)
        case "Busy Texture": Backdrop(.busyTexture)
        case "Model Render": CollectionArt.ModelThumbnail(model: Samples.models[0])
        case "Camera": CollectionArt.CameraStill(color: printer.color, progress: printer.progress)
        default: Backdrop(.photo)
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(printer.name, long: "\(printer.name) in the workshop")).textRole(.header).font(.headline)
                    Text(verbatim: printer.job ?? "").textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: Tokens.Spacing.s)
                Text(printer.progress, format: .percent.precision(.fractionLength(0)))
                    .textRole(.number)
                    .font(.title.weight(.semibold))
                    .monospacedDigit()
            }
            ProgressView(value: printer.progress)
                .tint(paused ? Color(Tokens.Color.Job.paused) : Color(Tokens.Color.Job.inProgress))
                .accessibilityHidden(true)
            HStack(spacing: Tokens.Spacing.s) {
                PrinterStateBadge(paused ? .paused : .printing)
                Spacer(minLength: 0)
                Text(context.text("\(SampleCards.minutes(printer.minutesLeft ?? 0)) left"))
                    .textRole(.number).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            }
            if context.flag("controls") {
                controlsOnTint(HStack(spacing: Tokens.Spacing.s) {
                    Button(paused ? context.text("Resume") : context.text("Pause"), systemImage: paused ? "play.fill" : "pause.fill") {
                        paused.toggle()
                    }
                    .actionButton(.secondary, fillsWidth: true)
                    .accessibilityIdentifier(context.id("pause"))
                    Button(context.text("Stop"), systemImage: "stop.fill", role: .destructive) {}
                        .actionButton(.secondary, fillsWidth: true)
                })
            }
        }
        .printingPlaceholder(isLoading: context.state == .loading)
        .paced(value: paused)
    }

    /// On tinted glass the controls take the label color, not the tint they sit on (rule 41).
    /// Elsewhere they set no tint: an explicit one would fill the bordered buttons with it.
    @ViewBuilder private func controlsOnTint(_ controls: some View) -> some View {
        if context.variant == "tinted" { controls.tint(Color.primary) } else { controls }
    }
}
