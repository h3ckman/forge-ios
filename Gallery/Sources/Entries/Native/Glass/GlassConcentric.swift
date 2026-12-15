// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassAndOverlaysEntries {
    static let concentricShapes = GalleryEntry(
        id: "native.concentric-shapes", name: "Concentric shapes",
        summary: "Corners that follow their container, so nested glass and art line up.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("card", "Inside a card"), Variant("panel", "Glass panel"), Variant("corners", "Mixed corners")],
        states: [.full],
        controls: [.choice("inset", "Inset", ["XS", "S", "M", "L"], initial: "S"),
                   .toggle("outline", "Show the container", true), .textLength],
        rules: [1, 13, 33, 34],
        builtFrom: ["ConcentricRectangle()", ".rect(corners: .concentric(minimum:), isUniform:)", ".containerShape(_:)",
                    ".glassEffect(_:in:)", ".clipShape(_:)", ".buttonBorderShape(.capsule)"],
        usedIn: ["Model cards", "Plate panels", "Sheets"],
        whenToUse: "Any shape inside another rounded shape: art in a card, a button at the edge of a sheet or a glass panel, a thumbnail in a cell. ConcentricRectangle takes its radius from the container minus the inset, so the gap stays even as the inset changes.",
        whenNotToUse: "A shape that stands alone on the page (a plain radius from the tokens is fine) or one far from its container's corners, where a matching curve means nothing. Don't pick a radius by eye for nested shapes.",
        motion: "None of its own; a concentric shape reshapes with its container as it resizes or morphs.",
        snippet: """
        VStack {
            art.clipShape(ConcentricRectangle())
            Button("Open") {}
                .buttonStyle(.glassProminent)
        }
        .padding(8)
        .containerShape(.rect(cornerRadius: 20))
        """,
        stage: .inline(minHeight: 360), backdrop: .photo
    ) { context in
        ConcentricStage(context: context)
    }
}

private extension EntryContext {
    var concentricInset: CGFloat {
        switch choice("inset") {
        case "XS": Tokens.Spacing.xs
        case "M": Tokens.Spacing.m
        case "L": Tokens.Spacing.l
        default: Tokens.Spacing.s
        }
    }
}

private struct ConcentricStage: View {
    let context: EntryContext
    @Environment(\.colorScheme) private var scheme

    private var model: Samples.Model { Samples.models[0] }
    private var outerRadius: CGFloat { Tokens.Radius.xl + Tokens.Spacing.s }

    var body: some View {
        Group {
            switch context.variant {
            case "panel": panel
            case "corners": corners
            default: card
            }
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 7)
        .paced(.forge(), value: context.concentricInset)
    }

    /// A solid card (content, rule 33) whose art and button follow its corners.
    private var card: some View {
        VStack(alignment: .leading, spacing: context.concentricInset) {
            GlassHeroArt(systemImage: model.systemImage)
                .clipShape(ConcentricRectangle(corners: .concentric(minimum: .fixed(Tokens.Radius.s)), isUniform: true))
                .accessibilityIdentifier(context.id("art"))
            Text(context.text(model.name, long: "\(model.name), the classic test boat"))
                .font(.headline)
                .padding(.horizontal, Tokens.Spacing.xs)
            Button {} label: {
                Text(context.text("Open on the Plate")).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle)
            .clipShape(ConcentricRectangle())
            .controlSize(.large)
            .accessibilityIdentifier(context.id("open"))
        }
        .padding(context.concentricInset)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: outerRadius))
        .containerShape(.rect(cornerRadius: outerRadius))
        .overlay { outline }
    }

    /// A floating glass panel with glass pieces inside that curve with it.
    private var panel: some View {
        VStack(spacing: context.concentricInset) {
            HStack(spacing: context.concentricInset) {
                piece("Nozzle", "215 °C", "flame.fill")
                piece("Bed", "60 °C", "square.bottomhalf.filled")
            }
            Button {} label: {
                Label(context.text("Pause"), systemImage: "pause.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            .accessibilityIdentifier(context.id("pause"))
        }
        .padding(context.concentricInset)
        .glassEffect(.regular, in: .rect(cornerRadius: outerRadius))
        .containerShape(.rect(cornerRadius: outerRadius))
        .overlay { outline }
    }

    private func piece(_ name: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Label(context.text(name), systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: value).font(.headline).monospacedDigit()
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: ConcentricRectangle())
    }

    /// Only some corners concentric: a top strip inside the card keeps its top corners with the
    /// card and squares its bottom ones.
    private var corners: some View {
        VStack(spacing: context.concentricInset) {
            Text(context.text("Printing · 42 %"))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.s)
                .background(Color(Tokens.Color.Printer.printing).opacity(scheme == .dark ? 0.35 : 0.2),
                            in: ConcentricRectangle(uniformTopCorners: .concentric, uniformBottomCorners: .fixed(Tokens.Radius.s)))
            HStack(spacing: context.concentricInset) {
                ForEach(Samples.models.prefix(3)) { model in
                    Image(systemName: model.systemImage)
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: Tokens.Spacing.xxxl * 1.5)
                        .background(model.color.gradient,
                                    in: ConcentricRectangle(uniformTopCorners: .fixed(Tokens.Radius.s), uniformBottomCorners: .concentric))
                        .accessibilityLabel(Text(context.text(model.name)))
                }
            }
        }
        .padding(context.concentricInset)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: outerRadius))
        .containerShape(.rect(cornerRadius: outerRadius))
        .overlay { outline }
        .accessibilityIdentifier(context.id("corners"))
    }

    @ViewBuilder private var outline: some View {
        if context.flag("outline") {
            RoundedRectangle(cornerRadius: outerRadius)
                .strokeBorder(Color(Tokens.Brand.emberGlow), style: StrokeStyle(lineWidth: 1, dash: [Tokens.Spacing.xs]))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
