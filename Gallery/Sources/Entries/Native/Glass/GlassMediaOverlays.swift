// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassAndOverlaysEntries {
    static let mediaOverlays = GalleryEntry(
        id: "native.media-overlays", name: "Media overlays",
        summary: "Scrims and overlays on media: words and marks over a photo or the camera, with scrims, panels, labels, capsules and a reticle.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("study", "All together"), Variant("scrims", "Gradient scrims"), Variant("panel", "Material panel"),
                   Variant("vibrant", "Vibrant label"), Variant("capsules", "Solid capsules"), Variant("reticle", "Outlined reticle")],
        states: [.full, .loading, .error],
        controls: [.textLength, .choice("photo", "Picture", ["Day", "Night", "Busy"], initial: "Night"),
                   .choice("strength", "Scrim", ["None", "Light", "Medium", "Strong"], initial: "Medium")],
        rules: [1, 22, 33, 41, 42, 43, 45],
        builtFrom: ["LinearGradient", ".overlay(alignment:)", ".background(.thinMaterial, in:)", ".foregroundStyle(.secondary)",
                    "Capsule", ".strokeBorder(_:lineWidth:)", ".buttonStyle(.glass)", ".glassEffect(.regular, in: .capsule)"],
        usedIn: ["Printer camera", "Discover", "Model page", "Capture"],
        whenToUse: "Text and marks that must read over a picture you don't control. A scrim darkens just the edge the words sit on; a material panel carries a block of readings; a vibrant label sits on that material; a solid capsule marks a state (Live, Failed) that has to be seen at once; an outlined reticle frames without hiding. Controls on top are glass. The overlay study in 0b picks one treatment each for the camera, the plate and photos from these.",
        whenNotToUse: "Glass on the words themselves, or a scrim over the whole picture. Never color alone for a state: the capsule says it in words too (rule 42). Not on a page's solid content.",
        motion: "Overlays fade in with the picture and the readings change in place. With Reduce Motion they appear at once. With Reduce Transparency the material panel turns nearly solid; with Increase Contrast the scrim is stronger.",
        snippet: """
        photo
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 120)
            }
            .overlay(alignment: .bottomLeading) {
                Text("Ender 3 Pro · 42 %").font(.headline).foregroundStyle(.white).padding()
            }
        """,
        stage: .inline(minHeight: 380), backdrop: .grouped
    ) { context in
        MediaOverlaysStage(context: context)
    }
}

private extension EntryContext {
    var overlayBackdrop: BackdropKind {
        switch choice("photo") {
        case "Day": .photo
        case "Busy": .busyTexture
        default: .darkPhoto
        }
    }

    var scrimOpacity: Double {
        switch choice("strength") {
        case "None": 0
        case "Light": 0.3
        case "Strong": 0.75
        default: 0.55
        }
    }
}

private struct MediaOverlaysStage: View {
    let context: EntryContext
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    private var printer: Samples.Printer { Samples.printers[0] }
    private var shows: (String) -> Bool { { part in context.variant == "study" || context.variant == part } }
    /// Increase Contrast strengthens the scrims (rule 45).
    private var scrim: Double { min(0.9, context.scrimOpacity + (contrast == .increased ? 0.2 : 0)) }

    var body: some View {
        // The picture keeps its shape, taller at the accessibility sizes, and grows further when
        // the overlays need more room, so none of them is cut at the largest sizes (UI-44).
        AtLeastAspectLayout(ratio: typeSize.isAccessibilitySize ? 9 / 16 : 3 / 4) {
            Group {
                switch context.state {
                case .loading:
                    VStack(spacing: Tokens.Spacing.s) {
                        ProgressView().controlSize(.large)
                        Text(context.text("Connecting to the camera…")).font(.subheadline.weight(.semibold))
                    }
                    .padding(Tokens.Spacing.l)
                    .background(.thinMaterial, in: .rect(cornerRadius: Tokens.Radius.l))
                case .error:
                    VStack(spacing: Tokens.Spacing.s) {
                        StateCapsule(text: context.text("Offline"), systemImage: "video.slash.fill",
                                     color: Color(Tokens.Color.Printer.offline))
                        Text(context.text("The camera stopped sending pictures.")).font(.subheadline).multilineTextAlignment(.center)
                        Button(context.text("Retry"), systemImage: "arrow.clockwise") {}
                            .buttonStyle(.glass)
                            .accessibilityIdentifier(context.id("retry"))
                    }
                    .padding(Tokens.Spacing.l)
                    .background(.thinMaterial, in: .rect(cornerRadius: Tokens.Radius.l))
                    .padding(Tokens.Spacing.l)
                default:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if context.state == .full { overlays }
        }
        .background {
            Backdrop(context.overlayBackdrop)
                .blur(radius: context.state == .full ? 0 : Tokens.Spacing.l)
        }
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .environment(\.colorScheme, .dark)
        .frame(maxWidth: Tokens.Spacing.xxxl * 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(context.id("media"))
    }

    private var overlays: some View {
        ZStack {
            if shows("scrims") {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(scrim), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: Tokens.Spacing.xxxl * 2)
                    Spacer()
                    LinearGradient(colors: [.clear, .black.opacity(scrim)], startPoint: .top, endPoint: .bottom)
                        .frame(height: Tokens.Spacing.xxxl * 3)
                }
                .accessibilityHidden(true)
            }
            // The reticle frames the space between the top row and the readings, so its corners
            // never cross the words at any text size.
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                topRow
                ZStack {
                    Color.clear
                    if shows("reticle") { reticle }
                }
                .frame(minHeight: shows("reticle") ? Tokens.Size.hitTarget * 2 : 0)
                if shows("panel") || shows("vibrant") { panel }
                if shows("scrims") { caption }
            }
            .padding(Tokens.Spacing.m)
        }
    }

    /// On the top scrim: the solid Live and state capsules, and glass controls.
    private var topRow: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.s) {
            if shows("capsules") {
                // The capsules wrap whole to the next line where they don't fit side by side.
                FlowLayout(spacing: Tokens.Spacing.s) {
                    StateCapsule(text: context.text("Live"), systemImage: "dot.radiowaves.left.and.right",
                                 color: Color(Tokens.Color.Printer.error))
                    StateCapsule(text: context.text("Printing"), systemImage: "printer.fill",
                                 color: Color(Tokens.Color.Printer.printing))
                }
            }
            Spacer(minLength: 0)
            if context.variant == "study" || context.variant == "scrims" {
                Button(context.text("Snapshot"), systemImage: "camera") {}
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityIdentifier(context.id("snapshot"))
            }
        }
    }

    /// Readings on a material, with vibrant hierarchical text.
    private var panel: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            if shows("panel") {
                FlowLayout(spacing: Tokens.Spacing.l) {
                    reading(context.text("Nozzle"), "\(printer.nozzle) °C", "flame.fill")
                    reading(context.text("Bed"), "\(printer.bed) °C", "square.bottomhalf.filled")
                    reading(context.text("Layer"), "112/240", "square.3.layers.3d")
                }
            }
            if shows("vibrant") {
                Text(context.text("tower.3mf · 1 h 12 min left", long: "tower.3mf on the Ender 3 Pro · 1 h 12 min left"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(context.text("Updated 2 s ago")).font(.caption).foregroundStyle(.tertiary)
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(context.id("panel"))
    }

    private func reading(_ name: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Label(name, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: value).font(.headline).monospacedDigit()
        }
    }

    /// White text on the bottom scrim: the one place a fixed color is right, because the scrim
    /// under it is always dark.
    private var caption: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(context.text(printer.name, long: "\(printer.name) in the workshop")).font(.headline)
            Text(context.text("Printing · 42 %")).font(.subheadline).monospacedDigit().opacity(0.85)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    /// Corner brackets and a center mark, outlined so the picture shows through.
    private var reticle: some View {
        ZStack {
            OverlayBrackets()
                .stroke(.white, style: StrokeStyle(lineWidth: Tokens.Spacing.xxs + 1, lineCap: .round))
                .shadow(color: .black.opacity(0.5), radius: Tokens.Spacing.xxs)
                .padding(.horizontal, Tokens.Spacing.xxl)
                .padding(.vertical, Tokens.Spacing.l)
            Image(systemName: "plus")
                .font(.title2.weight(.light))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.5), radius: Tokens.Spacing.xxs)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(context.text("Frame the nozzle")))
    }
}

/// A solid capsule for a state that must be seen at once: a color and words and a symbol
/// (rule 42), solid because it's content, not a control. The words are dark: the state colors
/// lighten under Increase Contrast, where white on them falls short of 4.5:1.
private struct StateCapsule: View {
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.bold))
            .foregroundStyle(.black)
            .padding(.horizontal, Tokens.Spacing.s)
            .padding(.vertical, Tokens.Spacing.xs)
            .background(color, in: .capsule)
    }
}

/// Lays its views out at the given width-to-height ratio, fitting the space offered as
/// `.aspectRatio(_:contentMode: .fit)` does, and taller when one of them needs more height at
/// that width; every view gets the whole frame.
private struct AtLeastAspectLayout: Layout {
    let ratio: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        func finite(_ value: CGFloat?) -> CGFloat? { value.flatMap { $0.isFinite ? $0 : nil } }
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        var width = finite(proposal.width) ?? ideal
        if let height = finite(proposal.height) { width = min(width, height * ratio) }
        let needed = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: max(width / ratio, needed))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews { subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
    }
}

private struct OverlayBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        let arm = min(rect.width, rect.height) * 0.16
        var path = Path()
        for (corner, dx, dy) in [(CGPoint(x: rect.minX, y: rect.minY), 1.0, 1.0), (CGPoint(x: rect.maxX, y: rect.minY), -1.0, 1.0),
                                 (CGPoint(x: rect.minX, y: rect.maxY), 1.0, -1.0), (CGPoint(x: rect.maxX, y: rect.maxY), -1.0, -1.0)] {
            path.move(to: CGPoint(x: corner.x, y: corner.y + dy * arm))
            path.addLine(to: corner)
            path.addLine(to: CGPoint(x: corner.x + dx * arm, y: corner.y))
        }
        return path
    }
}
