// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassAndOverlaysEntries {
    static let materials = GalleryEntry(
        id: "native.materials", name: "Materials",
        summary: "Blurred layers for content over a picture, from ultra-thin to the bar.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("ladder", "Every material", note: Self.tertiaryNote),
                   Variant("backdrops", "Over each backdrop", note: Self.tertiaryNote),
                   Variant("caption", "Caption over a render"), Variant("legend", "Legend over layers")],
        states: [.full],
        controls: [.textLength,
                   .choice("material", "Material", MaterialWeight.allCases.map(\.rawValue), initial: MaterialWeight.regular.rawValue),
                   .toggle("tertiary", "Tertiary text")],
        rules: [1, 31, 33, 35, 41, 45],
        builtFrom: [".ultraThinMaterial", ".thinMaterial", ".regularMaterial", ".thickMaterial", ".ultraThickMaterial", ".bar",
                    ".background(_:in:)", ".foregroundStyle(.secondary)", ".foregroundStyle(.tertiary)"],
        usedIn: ["G-code view legend", "Render captions", "Printer camera"],
        whenToUse: "Content that has to sit over a picture or the 3D view and stay readable: a caption strip on a render, the G-code legend, a temperature readout on the camera. Pick the thinnest material that keeps the text readable over the busiest part of what's behind. Text on it uses the hierarchical styles, which turn vibrant.",
        whenNotToUse: "Controls that float (use glass), and content on a solid page (use the solid surface). Never a fixed color for text on a material, and never a material over another material.",
        motion: "None of its own. What's behind moves under it, and the blur follows directly; with Reduce Transparency it turns nearly opaque.",
        snippet: """
        Text("Benchy · 0.20 mm · PLA")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding()
            .frame(maxWidth: .infinity)
            .background(.thinMaterial)
        """,
        stage: .inline(minHeight: 360), backdrop: .photo
    ) { context in
        MaterialsStage(context: context)
    }

    /// Why Tertiary text starts off: iOS draws the third level faint on the thinnest materials
    /// over a bright picture. HIG Materials allows it there and warns only against quaternary.
    private static let tertiaryNote: LocalizedStringResource = "Tertiary text starts off: on the thin materials over a bright picture, iOS draws it faint. Apple allows it there and keeps only quaternary off thin materials, so turn it on to see it as iOS draws it."
}

/// The materials from most see-through to most opaque, then the bar's.
private enum MaterialWeight: String, CaseIterable, Identifiable {
    case ultraThin = "Ultra thin", thin = "Thin", regular = "Regular", thick = "Thick", ultraThick = "Ultra thick", bar = "Bar"
    var id: String { rawValue }

    var material: Material {
        switch self {
        case .ultraThin: .ultraThinMaterial
        case .thin: .thinMaterial
        case .regular: .regularMaterial
        case .thick: .thickMaterial
        case .ultraThick: .ultraThickMaterial
        case .bar: .bar
        }
    }

    var code: String {
        switch self {
        case .ultraThin: ".ultraThinMaterial"
        case .thin: ".thinMaterial"
        case .regular: ".regularMaterial"
        case .thick: ".thickMaterial"
        case .ultraThick: ".ultraThickMaterial"
        case .bar: ".bar"
        }
    }
}

private extension EntryContext {
    var materialWeight: MaterialWeight { MaterialWeight(rawValue: choice("material")) ?? .regular }
}

private struct MaterialsStage: View {
    let context: EntryContext
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            switch context.variant {
            case "backdrops": overBackdrops
            case "caption": MaterialCaption(context: context)
            case "legend": MaterialLegend(context: context)
            default: ladder
            }
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 9)
    }

    /// Every material as a strip over the stage's backdrop, with the three text levels on it.
    private var ladder: some View {
        VStack(spacing: Tokens.Spacing.s) {
            ForEach(MaterialWeight.allCases) { weight in
                MaterialSwatch(context: context, weight: weight)
                    .accessibilityIdentifier(context.id("material-\(weight.id)"))
            }
        }
    }

    /// The chosen material over each of the five backdrops, named as the stage's backdrop menu
    /// names them; one to a row at compact width, where two would break their names.
    private var overBackdrops: some View {
        let column = sizeClass == .compact ? GridItem(.flexible(), spacing: Tokens.Spacing.s)
                                           : GridItem(.adaptive(minimum: Tokens.Spacing.xxxl * 3.5), spacing: Tokens.Spacing.s)
        return LazyVGrid(columns: [column], spacing: Tokens.Spacing.s) {
            ForEach(BackdropKind.allCases) { kind in
                Backdrop(kind)
                    .frame(minHeight: Tokens.Spacing.xxxl * 2.4)
                    .overlay { MaterialSwatch(context: context, weight: context.materialWeight, caption: Text(kind.name)).padding(Tokens.Spacing.s) }
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                    .accessibilityIdentifier(context.id("over-\(kind.rawValue)"))
            }
        }
    }
}

/// One material with primary, secondary and tertiary text on it.
private struct MaterialSwatch: View {
    let context: EntryContext
    let weight: MaterialWeight
    var caption: Text?

    var body: some View {
        let title = (caption ?? Text(context.text(weight.rawValue))).font(.headline)
        let code = CodeName(code: weight.code)
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer(minLength: Tokens.Spacing.xs)
                    code
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) { title; code }
            }
            Text(context.text("Nozzle 215 °C · Bed 60 °C")).font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if context.flag("tertiary") {
                Text(context.text("Updated a moment ago")).font(.caption).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(weight.material, in: .rect(cornerRadius: Tokens.Radius.m))
    }
}

/// A material's name in code, on one line and never broken inside it: past the swatch's width
/// at the largest text sizes it scrolls instead of being cut (UI-44).
private struct CodeName: View {
    let code: String

    var body: some View {
        let text = Text(verbatim: code).font(.caption.monospaced()).foregroundStyle(.secondary).fixedSize()
        ViewThatFits(in: .horizontal) {
            text
            ScrollView(.horizontal) { text }.scrollIndicators(.hidden)
        }
    }
}

/// A render with its caption strip on a material, and beside it a solid card: content stays
/// solid, the material only carries text over the picture (rule 33).
private struct MaterialCaption: View {
    let context: EntryContext
    private var model: Samples.Model { Samples.models[0] }

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            GlassHeroArt(systemImage: model.systemImage, backdrop: .photo)
                .overlay(alignment: .bottom) {
                    HStack {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(model.name, long: "\(model.name), the classic test boat")).font(.headline)
                            Text(context.text("0.20 mm · \(model.material) · \(model.grams) g")).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(context.text(model.license)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, Tokens.Spacing.m)
                    .padding(.vertical, Tokens.Spacing.s)
                    .background(context.materialWeight.material)
                }
                .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                .accessibilityIdentifier(context.id("caption"))
            HStack {
                Label(context.text("Last print finished in 52 min"), systemImage: "checkmark.circle.fill")
                    .symbolRenderingMode(.multicolor)
                Spacer()
            }
            .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
        }
    }
}

/// The G-code view's legend: feature colors and their names on a material over the busiest
/// backdrop there is, printed layers.
private struct MaterialLegend: View {
    let context: EntryContext

    private var features: [(String, Color)] {
        [("outerWall", "Outer wall"), ("innerWall", "Inner wall"), ("sparseInfill", "Sparse infill"),
         ("solidInfill", "Solid infill"), ("bridge", "Bridge"), ("support", "Support")].compactMap { key, name in
            Tokens.GCode.Feature.byName[key].map { (name, Color($0)) }
        }
    }

    var body: some View {
        Backdrop(.busyTexture)
            .frame(minHeight: Tokens.Spacing.xxxl * 6)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text(context.text("Features")).font(.headline)
                    ForEach(features, id: \.0) { name, color in
                        HStack(spacing: Tokens.Spacing.s) {
                            RoundedRectangle(cornerRadius: Tokens.Radius.s / 2)
                                .fill(color)
                                .frame(width: Tokens.Spacing.l, height: Tokens.Spacing.s)
                            Text(context.text(name)).font(.subheadline)
                        }
                    }
                    Text(context.text("Layer 112 of 240")).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                .padding(Tokens.Spacing.m)
                .background(context.materialWeight.material, in: .rect(cornerRadius: Tokens.Radius.l))
                .padding(Tokens.Spacing.m)
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .accessibilityIdentifier(context.id("legend"))
    }
}
