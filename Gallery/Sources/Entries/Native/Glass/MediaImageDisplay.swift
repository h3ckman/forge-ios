// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension MediaAndCaptureEntries {
    static let imageDisplay = GalleryEntry(
        id: "native.image-display", name: "Image display",
        summary: "Sizing, cropping, clipping and scaling a picture, and symbols beside photos.",
        group: .mediaAndCapture, layer: .native,
        variants: [Variant("content-mode", "Fill and Fit"), Variant("clip", "Clip shapes"), Variant("interpolation", "Interpolation"),
                   Variant("symbols", "Symbols on a photo"), Variant("rendering", "Rendering modes")],
        states: [.full, .loading],
        controls: [.textLength, .choice("ratio", "Frame", ["4:3", "1:1", "16:9", "3:4"]),
                   .choice("mode", "Content mode", ["Fill", "Fit"]),
                   .choice("photo", "Picture", ["Day", "Night", "Busy"])],
        rules: [1, 13, 22, 35, 36, 43],
        builtFrom: ["Image(uiImage:)", ".resizable()", ".aspectRatio(_:contentMode:)", ".scaledToFill()", ".scaledToFit()",
                    ".clipShape(_:)", "ConcentricRectangle", ".containerShape(_:)", ".interpolation(_:)",
                    ".symbolRenderingMode(_:)", ".symbolColorRenderingMode(.gradient)", ".imageScale(_:)",
                    ".renderingMode(.template)"],
        usedIn: ["Discover", "Model page", "Projects", "Printer camera"],
        whenToUse: "Every picture in content. Fill and crop for thumbnails and heroes, where the frame matters more than the edges; Fit for a photo someone is judging, where every edge matters. Clip to a shape that follows its container (concentric) rather than a radius of your own. Symbols for what a thing is or does; photos for the thing itself.",
        whenNotToUse: "Don't stretch a photo out of its proportions, don't scale small art up with smoothing turned off unless it's pixel art, and don't set symbol sizes in points: give them a text style.",
        motion: "None of its own: a change of frame or mode lands at once. Symbols swap with their replace effect where an entry changes them.",
        snippet: """
        Image(uiImage: photo)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(maxWidth: .infinity)
            .aspectRatio(4 / 3, contentMode: .fit)
            .clipShape(ConcentricRectangle())
            .containerShape(.rect(cornerRadius: 20))
        """,
        stage: .inline(minHeight: 340), backdrop: .grouped
    ) { context in
        ImageDisplayStage(context: context)
    }
}

private extension EntryContext {
    var displayRatio: CGFloat {
        switch choice("ratio") {
        case "1:1": 1
        case "16:9": 16 / 9
        case "3:4": 3 / 4
        default: 4 / 3
        }
    }

    var displayBackdrop: BackdropKind {
        switch choice("photo") {
        case "Night": .darkPhoto
        case "Busy": .busyTexture
        default: .photo
        }
    }
}

private struct ImageDisplayStage: View {
    let context: EntryContext
    @State private var photo: UIImage?

    var body: some View {
        Group {
            switch context.variant {
            case "clip": clipShapes
            case "interpolation": ImageInterpolationSample(context: context)
            case "symbols": SymbolsOnPhoto(context: context)
            case "rendering": RenderingModes(context: context, photo: photo)
            default: contentModes
            }
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 9)
        .redacted(reason: context.state == .loading ? .placeholder : [])
        .onAppear { photo = image(context.displayBackdrop) }
        .onChange(of: context.displayBackdrop) { photo = image(context.displayBackdrop) }
    }

    private func image(_ kind: BackdropKind) -> UIImage? {
        GlassSamplePhoto.image(kind)
    }

    /// The same photo in the same frame, filled (cropped) and fitted (letterboxed).
    private var contentModes: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.m) {
            framed(mode: .fill, title: context.text("Fill"), detail: context.text("Crops the edges"))
            framed(mode: .fit, title: context.text("Fit"), detail: context.text("Shows it all"))
        }
        .accessibilityIdentifier(context.id("content-modes"))
    }

    private func framed(mode: ContentMode, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Rectangle()
                .fill(.quaternary)
                .aspectRatio(context.displayRatio, contentMode: .fit)
                .overlay { picture(mode: mode) }
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                .overlay { RoundedRectangle(cornerRadius: Tokens.Radius.l).strokeBorder(.separator) }
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func picture(mode: ContentMode) -> some View {
        if context.state == .loading {
            ProgressView()
        } else if let photo {
            Image(uiImage: photo)
                .resizable()
                .aspectRatio(contentMode: mode)
                .accessibilityLabel(Text(context.text("Benchy on the plate")))
        }
    }

    /// One photo clipped to the shapes we use: concentric with its card, a circle for an
    /// avatar-like source, a capsule for a chip, and a plain rectangle that bleeds.
    private var clipShapes: some View {
        let mode: ContentMode = context.choice("mode") == "Fit" ? .fit : .fill
        return VStack(spacing: Tokens.Spacing.m) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Rectangle()
                    .fill(.quaternary)
                    .aspectRatio(context.displayRatio, contentMode: .fit)
                    .overlay { picture(mode: mode) }
                    .clipShape(ConcentricRectangle())
                    .accessibilityIdentifier(context.id("concentric"))
                Text(context.text("Concentric with its card", long: "Concentric: the corners follow the card around it"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Tokens.Spacing.xs)
            }
            .padding(Tokens.Spacing.s)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            .containerShape(.rect(cornerRadius: Tokens.Radius.xl))

            HStack(spacing: Tokens.Spacing.m) {
                shapeSample(AnyShape(.circle), name: context.text("Circle"))
                shapeSample(AnyShape(.capsule), name: context.text("Capsule"), wide: true)
                shapeSample(AnyShape(.rect), name: context.text("Rectangle"))
            }
        }
    }

    private func shapeSample(_ shape: AnyShape, name: String, wide: Bool = false) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Rectangle()
                .fill(.quaternary)
                .frame(width: Tokens.Size.hitTarget * (wide ? 2 : 1.4), height: Tokens.Size.hitTarget * 1.4)
                .overlay { picture(mode: .fill) }
                .clipShape(shape)
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A tiny version of the photo, scaled up three ways: no smoothing keeps hard pixels (for
/// pixel art or a layer map), low and high smooth it.
private struct ImageInterpolationSample: View {
    let context: EntryContext
    @State private var tiny: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(spacing: Tokens.Spacing.s) {
                sample(.none, name: context.text("None"))
                sample(.low, name: context.text("Low"))
                sample(.high, name: context.text("High"))
            }
            Text(context.text("A 32 × 24 picture shown large.", long: "The same 32 by 24 pixel picture, shown large with each interpolation."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .onAppear { tiny = render() }
        .onChange(of: context.displayBackdrop) { tiny = render() }
    }

    private func render() -> UIImage? {
        let renderer = ImageRenderer(content: GlassHeroArt(systemImage: "sailboat.fill", backdrop: context.displayBackdrop)
            .frame(width: 32, height: 24))
        renderer.scale = 1
        return renderer.uiImage
    }

    private func sample(_ interpolation: Image.Interpolation, name: String) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Group {
                if context.state == .loading {
                    ProgressView()
                } else if let tiny {
                    Image(uiImage: tiny)
                        .interpolation(interpolation)
                        .resizable()
                        .scaledToFill()
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(4 / 3, contentMode: .fit)
            .background(.quaternary)
            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            .accessibilityLabel(Text(context.text("Benchy, interpolation \(name)")))
            Text(name).font(.caption.weight(.semibold))
        }
        .accessibilityIdentifier(context.id("interpolation-\(name.lowercased())"))
    }
}

/// Symbols over a photo: the same printer symbol in each rendering mode, on the backdrop the
/// Picture control picks, in a solid chip so it reads (rule 33: content stays solid).
private struct SymbolsOnPhoto: View {
    let context: EntryContext

    private let symbols: [(String, String)] = [
        ("printer.fill", "Printer"), ("thermometer.medium", "Nozzle"), ("fan.fill", "Fan"),
        ("exclamationmark.triangle.fill", "Warning"), ("checkmark.circle.fill", "Done"),
    ]

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            ForEach(SymbolMode.allCases) { mode in
                HStack(spacing: Tokens.Spacing.s) {
                    Text(context.text(mode.name))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(minWidth: Tokens.Spacing.xxxl * 2, alignment: .leading)
                    ForEach(symbols, id: \.0) { symbol, name in
                        mode.apply(Image(systemName: symbol))
                            .font(.title2)
                            .frame(minWidth: Tokens.Size.hitTarget * 0.8)
                            .accessibilityLabel(Text(context.text(name)))
                    }
                }
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.s)
                .background(.black.opacity(0.35), in: .capsule)
            }
        }
        .padding(Tokens.Spacing.l)
        .background { Backdrop(context.displayBackdrop) }
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityIdentifier(context.id("symbols"))
    }
}

private enum SymbolMode: String, CaseIterable, Identifiable {
    case monochrome, hierarchical, palette, multicolor, gradient
    var id: String { rawValue }

    var name: String {
        switch self {
        case .monochrome: "Monochrome"
        case .hierarchical: "Hierarchical"
        case .palette: "Palette"
        case .multicolor: "Multicolor"
        case .gradient: "Gradient"
        }
    }

    @ViewBuilder func apply(_ image: Image) -> some View {
        switch self {
        case .monochrome:
            image.symbolRenderingMode(.monochrome).foregroundStyle(.white)
        case .hierarchical:
            image.symbolRenderingMode(.hierarchical).foregroundStyle(.white)
        case .palette:
            image.symbolRenderingMode(.palette).foregroundStyle(.white, .tint)
        case .multicolor:
            image.symbolRenderingMode(.multicolor).foregroundStyle(.white)
        case .gradient:
            image.symbolRenderingMode(.hierarchical).symbolColorRenderingMode(.gradient).foregroundStyle(.white)
        }
    }
}

/// `renderingMode`: a photo as it is, and the same picture as a template that takes the
/// foreground style, the way a symbol does. Beside them a symbol at each image scale.
private struct RenderingModes: View {
    let context: EntryContext
    let photo: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            HStack(spacing: Tokens.Spacing.m) {
                tile(context.text("Original")) {
                    if let photo { Image(uiImage: photo).renderingMode(.original).resizable().scaledToFill() }
                }
                tile(context.text("Template")) {
                    if let photo {
                        Image(uiImage: photo).renderingMode(.template).resizable().scaledToFill().foregroundStyle(.secondary)
                    }
                }
            }
            HStack(alignment: .lastTextBaseline, spacing: Tokens.Spacing.l) {
                ForEach([("Small", Image.Scale.small), ("Medium", .medium), ("Large", .large)], id: \.0) { name, scale in
                    VStack(spacing: Tokens.Spacing.xs) {
                        Image(systemName: Samples.models[0].systemImage)
                            .imageScale(scale)
                            .font(.title2)
                            .foregroundStyle(.tint)
                        Text(context.text(name)).font(.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Spacer()
            }
            .padding(Tokens.Spacing.m)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
        }
        .accessibilityIdentifier(context.id("rendering"))
    }

    private func tile(_ name: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Rectangle()
                .fill(.quaternary)
                .aspectRatio(context.displayRatio, contentMode: .fit)
                .overlay { content() }
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            Text(name).font(.headline)
        }
    }
}
