// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Sample data and art for the collection patterns: Discover's stories, print timelapses, how
// each model fits the sample printer, and art drawn in code (no assets, rule 29).

extension Samples {
    /// A story on Discover: a kicker, a headline and a line, drawn over its own art.
    struct EditorialStory: Identifiable, Hashable, Sendable {
        let id: String
        let eyebrow: String
        let headline: String
        let summary: String
        let systemImage: String
        let color: Color
    }

    static let editorialStories: [EditorialStory] = [
        EditorialStory(id: "hinges", eyebrow: "Technique", headline: "Print-in-place hinges that move on the first try",
                       summary: "Clearances, orientation and the one setting that matters.", systemImage: "door.left.hand.open",
                       color: .indigo),
        EditorialStory(id: "calibration", eyebrow: "Collection", headline: "Ten calibration prints worth keeping",
                       summary: "From the cube to the temperature tower: what each one tells you.", systemImage: "ruler.fill",
                       color: .orange),
        EditorialStory(id: "gridfinity", eyebrow: "Explainer", headline: "Gridfinity, explained in five bins",
                       summary: "Why a 42 mm grid took over workshop drawers.", systemImage: "square.grid.3x3.fill", color: .teal),
        EditorialStory(id: "silk", eyebrow: "Materials", headline: "Silk PLA without the stringing",
                       summary: "Slower, cooler and drier: a recipe for shine.", systemImage: "sparkles", color: .pink),
        EditorialStory(id: "vase", eyebrow: "Weekend project", headline: "A spiral vase in one continuous line",
                       summary: "Vase mode turns a single wall into something worth keeping.", systemImage: "waterbottle.fill",
                       color: .mint),
    ]

    /// How a model fits the sample printer (the Ender 3 Pro's 220 mm bed).
    static func fit(_ model: Model) -> PrinterFit {
        if model.id.hasPrefix("gear") { return .tooBig }
        if model.id.hasPrefix("vase") || model.id.hasPrefix("tower") { return .tight }
        return .fits
    }

    /// The printer models are checked against.
    static let fitPrinter = "Ender 3 Pro"

    /// A print's timelapse, for media cards: its length in seconds.
    static func timelapseSeconds(_ model: Model) -> Int { 18 + model.minutes / 4 }
}

/// Art for the collection patterns, drawn from shapes and symbols.
enum CollectionArt {
    /// A model's picture: its symbol standing on a build plate, in its color, with faint
    /// printed layer lines across it.
    struct ModelThumbnail: View {
        let model: Samples.Model

        var body: some View {
            GeometryReader { proxy in
                let side = min(proxy.size.width, proxy.size.height)
                ZStack {
                    LinearGradient(colors: [model.color.mix(with: .white, by: 0.25), model.color.mix(with: .black, by: 0.35)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Ellipse()
                        .fill(.black.opacity(0.22))
                        .frame(width: side * 0.78, height: side * 0.16)
                        .offset(y: side * 0.3)
                    Image(systemName: model.systemImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: side * 0.56, height: side * 0.56)
                        .foregroundStyle(.white.gradient)
                        .overlay {
                            LayerLines(spacing: max(2, side / 60))
                                .foregroundStyle(model.color.mix(with: .black, by: 0.2).opacity(0.35))
                                .mask {
                                    Image(systemName: model.systemImage).resizable().scaledToFit()
                                }
                        }
                        .shadow(color: .black.opacity(0.3), radius: side * 0.03, y: side * 0.02)
                        .offset(y: -side * 0.02)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .accessibilityHidden(true)
        }
    }

    /// A camera's view into a printer: the enclosure, the bed, and the part printed so far in
    /// the filament's color under the hot end. Offline, a still frame dimmed with no part.
    struct CameraStill: View {
        let color: Color
        let progress: Double
        var offline = false

        var body: some View {
            Canvas { context, size in
                let w = size.width, h = size.height
                context.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .linearGradient(Gradient(colors: [Color(white: 0.16), Color(white: 0.05)]),
                                                   startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                // A warm light at the top of the enclosure.
                context.fill(Path(ellipseIn: CGRect(x: w * 0.2, y: -h * 0.35, width: w * 0.6, height: h * 0.6)),
                             with: .radialGradient(Gradient(colors: [Color(Tokens.Brand.emberGlow).opacity(offline ? 0.05 : 0.28), .clear]),
                                                   center: CGPoint(x: w * 0.5, y: -h * 0.05), startRadius: 0, endRadius: w * 0.45))
                // The bed, in perspective.
                var bed = Path()
                bed.move(to: CGPoint(x: w * 0.14, y: h * 0.86))
                bed.addLine(to: CGPoint(x: w * 0.86, y: h * 0.86))
                bed.addLine(to: CGPoint(x: w * 0.74, y: h * 0.66))
                bed.addLine(to: CGPoint(x: w * 0.26, y: h * 0.66))
                bed.closeSubpath()
                context.fill(bed, with: .color(Color(white: 0.32)))
                context.stroke(bed, with: .color(Color(white: 0.45)), lineWidth: 1)
                // The part, layer by layer.
                let partWidth = w * 0.22
                let partBottom = h * 0.78
                let partHeight = h * 0.36 * max(0, min(progress, 1))
                if !offline, partHeight > 0 {
                    let layers = max(1, Int(partHeight / max(2, h / 90)))
                    for layer in 0..<layers {
                        let y = partBottom - Double(layer + 1) * partHeight / Double(layers)
                        let rect = CGRect(x: w * 0.5 - partWidth / 2, y: y, width: partWidth, height: partHeight / Double(layers) * 0.9)
                        let shade = layer == layers - 1 ? 0.0 : 0.12 * Double(layer % 2)
                        context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color.mix(with: .black, by: 0.15 + shade)))
                    }
                }
                // The gantry and hot end, just above the top of the part.
                let top = partBottom - partHeight
                context.fill(Path(CGRect(x: w * 0.08, y: top - h * 0.16, width: w * 0.84, height: h * 0.035)),
                             with: .color(Color(white: 0.24)))
                let head = CGRect(x: w * 0.5 - w * 0.06, y: top - h * 0.15, width: w * 0.12, height: h * 0.11)
                context.fill(Path(roundedRect: head, cornerRadius: 3), with: .color(Color(white: 0.62)))
                var nozzle = Path()
                nozzle.move(to: CGPoint(x: w * 0.5 - w * 0.015, y: head.maxY))
                nozzle.addLine(to: CGPoint(x: w * 0.5 + w * 0.015, y: head.maxY))
                nozzle.addLine(to: CGPoint(x: w * 0.5, y: top - 1))
                nozzle.closeSubpath()
                context.fill(nozzle, with: .color(Color(Tokens.Brand.emberGlow).opacity(offline ? 0.2 : 0.9)))
            }
            .saturation(offline ? 0 : 1)
            .overlay {
                if offline {
                    Image(systemName: "video.slash.fill").font(.title2).foregroundStyle(.white.opacity(0.7))
                }
            }
            .accessibilityHidden(true)
        }
    }

    /// A story's art: an infill pattern in its color, with its symbol large over it.
    struct StoryArt: View {
        let story: Samples.EditorialStory

        var body: some View {
            GeometryReader { proxy in
                let side = min(proxy.size.width, proxy.size.height)
                ZStack {
                    LinearGradient(colors: [story.color.mix(with: .white, by: 0.15), story.color.mix(with: .black, by: 0.45)],
                                   startPoint: .top, endPoint: .bottom)
                    Canvas { context, size in
                        // Gyroid-like infill: offset sine waves, the pattern printers fill parts with.
                        let rows = 9
                        for row in 0..<rows {
                            var wave = Path()
                            let baseline = size.height * (Double(row) + 0.5) / Double(rows)
                            let amplitude = size.height / Double(rows) * 0.45
                            let shift = row.isMultiple(of: 2) ? 0 : Double.pi
                            for step in 0...48 {
                                let x = size.width * Double(step) / 48
                                let y = baseline + sin(Double(step) / 48 * .pi * 4 + shift) * amplitude
                                if step == 0 { wave.move(to: CGPoint(x: x, y: y)) } else { wave.addLine(to: CGPoint(x: x, y: y)) }
                            }
                            context.stroke(wave, with: .color(.white.opacity(0.14)), lineWidth: max(1.5, size.height / 120))
                        }
                    }
                    Image(systemName: story.systemImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: side * 0.42, height: side * 0.42)
                        .foregroundStyle(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.25), radius: side * 0.04, y: side * 0.02)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .accessibilityHidden(true)
        }
    }

    /// Thin horizontal stripes, like the layers of a print.
    private struct LayerLines: Shape {
        let spacing: CGFloat

        func path(in rect: CGRect) -> Path {
            var path = Path()
            var y = rect.minY
            while y < rect.maxY {
                path.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: spacing / 2))
                y += spacing
            }
            return path
        }
    }
}

// MARK: - A model's page, preview and menu

/// The page a model card zooms into: its picture, name, marks, facts and the two actions.
struct CollectionModelPage: View {
    let model: Samples.Model
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Side by side, or stacked at the accessibility sizes, where three columns of values crush.
    private var factsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.s))
                                            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.l))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                CollectionArt.ModelThumbnail(model: model)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text(context.text(model.name)).textRole(.title).font(.title.bold())
                    Text(context.text("by \(model.author)")).font(.subheadline).foregroundStyle(.secondary)
                }
                CardMarks(collectionMarks(model, context: context, fit: true))
                factsLayout {
                    fact(context.text("Print time"), Text(Duration.seconds(model.minutes * 60),
                                                          format: .units(allowed: [.hours, .minutes], width: .abbreviated)))
                    Divider()
                    fact(context.text("Filament"), Text(verbatim: "\(model.grams) g"))
                    Divider()
                    fact(context.text("Material"), Text(verbatim: model.material))
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, Tokens.Spacing.s)
                Text(context.text("A sample model from the Gallery. It prints without supports at 0.2 mm layers, and its picture is drawn from its symbol."))
                    .font(.body)
                VStack(spacing: Tokens.Spacing.s) {
                    Button(context.text("Open on the Plate"), systemImage: "cube") {}
                        .actionButton(.primary, fillsWidth: true)
                    Button(context.text("Add to Library"), systemImage: "folder.badge.plus") {}
                        .actionButton(.secondary, fillsWidth: true)
                }
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(context.text(model.name))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
            }
        }
    }

    private func fact(_ label: String, _ value: Text) -> some View {
        VStack(spacing: Tokens.Spacing.xxs) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            value.textRole(.number).font(.headline).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// What a touch and hold shows above a model's context menu: a bigger picture and its facts.
struct CollectionModelPreview: View {
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            CollectionArt.ModelThumbnail(model: model)
                .aspectRatio(4 / 3, contentMode: .fit)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name)).font(.headline)
                Text(context.text("\(model.author) · \(model.material) · \(model.grams) g")).font(.subheadline).foregroundStyle(.secondary)
                CardMarks(collectionMarks(model, context: context, fit: true)).padding(.top, Tokens.Spacing.xs)
            }
            .padding([.horizontal, .bottom], Tokens.Spacing.m)
        }
        .frame(width: 320)
        .background(Backdrop.groupedSurface)
    }
}

/// A model's context menu: Open, Pin, Share, Add to Queue, Print Again (dimmed when it never
/// printed), then Delete last in red (rule 19).
struct CollectionModelMenu: View {
    let model: Samples.Model
    let context: EntryContext
    var isPinned = false
    var pin: (() -> Void)?
    var open: (() -> Void)?

    var body: some View {
        Button(context.text("Open"), systemImage: "arrow.up.forward.square") { open?() }
        if let pin {
            Button(isPinned ? context.text("Unpin") : context.text("Pin"), systemImage: isPinned ? "pin.slash" : "pin", action: pin)
        }
        Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
        Button(context.text("Add to Queue"), systemImage: "text.line.last.and.arrowtriangle.forward") {}
        Button(context.text("Print Again"), systemImage: "arrow.clockwise") {}
            .disabled(!model.id.hasPrefix("benchy") && !model.id.hasPrefix("bin"))
        Divider()
        Button(context.text("Delete"), systemImage: "trash", role: .destructive) {}
    }
}

/// A model's marks: how it fits (when `fit`), its license and its material.
@MainActor func collectionMarks(_ model: Samples.Model, context: EntryContext, fit: Bool) -> [CardMark] {
    var marks: [CardMark] = []
    if fit {
        marks.append(ModelCard<EmptyView>.mark(Samples.fit(model), printer: Text(context.text(Samples.fitPrinter))))
    }
    marks.append(CardMark(id: "license", title: Text(verbatim: model.license), systemImage: "c.circle"))
    return marks
}
