// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The ways words and marks sit over a picture you don't control (forge `00-phase-0.md`, "The
/// overlay study"). Controls are always glass (rule 33); these are for what the controls sit
/// beside: readings, titles, marks.
public enum OverlayTreatment: String, CaseIterable, Identifiable, Sendable {
    /// Readings in glass capsules, beside glass controls.
    case glassControls
    /// A block of readings on a material panel.
    case materialPanels
    /// Gradients that darken the top and bottom edges, with white words on them.
    case scrims
    /// Vibrant words straight on a thin material strip.
    case vibrantLabels
    /// Opaque dark capsules, one per reading.
    case solidCapsules
    /// Outlined marks and capsules: a line with a dark halo, nothing filled.
    case outlinedReticles

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .glassControls: LocalizedStringResource("Glass controls", bundle: .module, comment: "Overlay treatment: name")
        case .materialPanels: LocalizedStringResource("Material panels", bundle: .module, comment: "Overlay treatment: name")
        case .scrims: LocalizedStringResource("Top and bottom scrims", bundle: .module, comment: "Overlay treatment: name")
        case .vibrantLabels: LocalizedStringResource("Vibrant labels", bundle: .module, comment: "Overlay treatment: name")
        case .solidCapsules: LocalizedStringResource("Solid capsules", bundle: .module, comment: "Overlay treatment: name")
        case .outlinedReticles: LocalizedStringResource("Outlined reticles", bundle: .module, comment: "Overlay treatment: name")
        }
    }

    public var systemImage: String {
        switch self {
        case .glassControls: "circle.circle"
        case .materialPanels: "rectangle.on.rectangle"
        case .scrims: "square.tophalf.filled"
        case .vibrantLabels: "textformat"
        case .solidCapsules: "capsule.fill"
        case .outlinedReticles: "viewfinder"
        }
    }
}

/// The three kinds of picture overlays sit on, each with the treatment the overlay study
/// recommends for it (checkpoint 0b confirms them).
public enum OverlayMedia: String, CaseIterable, Identifiable, Sendable {
    /// A printer's camera, and later capture: live, unpredictable, often dark with one bright light.
    case camera
    /// The 3D plate: our own canvas, quiet, following Light and Dark.
    case plate
    /// Photos and renders on model pages and Discover: bright, varied, someone else's.
    case photo

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .camera: LocalizedStringResource("Camera", bundle: .module, comment: "Overlay media: name")
        case .plate: LocalizedStringResource("Plate", bundle: .module, comment: "Overlay media: name")
        case .photo: LocalizedStringResource("Photos", bundle: .module, comment: "Overlay media: name")
        }
    }

    public var systemImage: String {
        switch self {
        case .camera: "web.camera"
        case .plate: "cube.transparent"
        case .photo: "photo"
        }
    }

    /// The treatment the overlay study recommends.
    public var recommended: OverlayTreatment {
        switch self {
        case .camera: .scrims
        case .plate: .glassControls
        case .photo: .materialPanels
        }
    }
}

// MARK: - The pieces

/// A gradient that darkens one edge of a picture so white words on it read (rule 41). Stronger
/// with Increase Contrast; it's not a transparency effect, so Reduce Transparency leaves it.
///
/// By default it fades across its whole height. With `fade`, it stays at its darkest and fades
/// only over that last length, so a scrim sized to a block of words keeps every line on the
/// dark part, however tall the words grow.
public struct MediaScrim: View {
    private let edge: VerticalEdge
    private let strength: Double
    private let fade: CGFloat?
    @Environment(\.colorSchemeContrast) private var contrast

    /// - Parameters:
    ///   - strength: the darkest the edge gets, 0…1.
    ///   - fade: the length at the far end over which it fades; nil fades across all of it.
    public init(_ edge: VerticalEdge, strength: Double = 0.62, fade: CGFloat? = nil) {
        self.edge = edge
        self.strength = strength
        self.fade = fade
    }

    public var body: some View {
        let dark = Color.black.opacity(min(0.92, strength + (contrast == .increased ? 0.22 : 0)))
        let gradient = LinearGradient(stops: [.init(color: dark, location: 0), .init(color: dark.opacity(0.55), location: 0.45),
                                              .init(color: .clear, location: 1)],
                                      startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top)
        Group {
            if let fade {
                VStack(spacing: 0) {
                    if edge == .bottom { gradient.frame(height: fade) }
                    dark
                    if edge == .top { gradient.frame(height: fade) }
                }
            } else {
                gradient
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A block of readings on a material, which blurs the picture behind so the words don't depend
/// on it. iOS draws the material nearly opaque with Reduce Transparency; Increase Contrast adds
/// an edge.
public struct OverlayPanel<Content: View>: View {
    private let content: Content
    @Environment(\.colorSchemeContrast) private var contrast

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content
            .padding(Tokens.Spacing.m)
            .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.l))
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: Tokens.Radius.l).strokeBorder(.primary.opacity(0.45), lineWidth: 1)
                }
            }
    }
}

/// A short label on a capsule over a picture: opaque so it reads over anything. `fill` is the
/// capsule's color for a state (Live, Failed), which then says it in words too (rule 42); nil
/// is a dark capsule for instructions and readings. It's a `Label` in `CapsuleLabelStyle`'s scrim.
public struct OverlayCapsule: View {
    private let title: Text
    private let systemImage: String?
    private let fill: Color?

    public init(_ title: Text, systemImage: String? = nil, fill: Color? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.fill = fill
    }

    public var body: some View {
        Label {
            title.lineLimit(1)
        } icon: {
            if let systemImage { Image(systemName: systemImage).imageScale(.small) }
        }
        .labelStyle(CapsuleLabelStyle(.scrim(fill), size: .small))
    }
}

/// The Live mark on a camera picture: a red capsule that says Live, its dot pulsing while motion
/// is allowed.
public struct LiveMark: View {
    @Environment(\.forgeMotion) private var motion

    public init() {}

    public var body: some View {
        OverlayCapsule(Text("Live", bundle: .module, comment: "Camera: the mark on a live picture"),
                       systemImage: "circle.fill", fill: .red)
            .symbolEffect(.pulse, options: .repeating, isActive: !motion.reduced && motion.speed > 0)
    }
}

/// An instruction over the camera or the plate: one short line, centered, a `Label` in
/// `CapsuleLabelStyle`'s scrim at the large size.
public struct InstructionCapsule: View {
    private let text: Text
    private let systemImage: String?

    public init(_ text: Text, systemImage: String? = nil) {
        self.text = text
        self.systemImage = systemImage
    }

    public var body: some View {
        Label {
            text.textRole(.body).multilineTextAlignment(.center)
        } icon: {
            if let systemImage { Image(systemName: systemImage) }
        }
        .labelStyle(CapsuleLabelStyle(.scrim(), size: .large))
        .font(.subheadline.weight(.semibold))
    }
}

/// An outlined mark that frames without hiding: white lines with a dark halo, so they read on
/// bright and dark parts of a picture alike. Thicker with Increase Contrast.
public struct Reticle: View {
    public enum Style: Sendable {
        /// Four corner brackets: a guide frame.
        case corners
        /// A small square with a center dot: where focus and exposure are set.
        case focus
        /// A ring with a cross: a target to aim at.
        case target
    }

    private let style: Style
    @Environment(\.colorSchemeContrast) private var contrast

    public init(_ style: Style = .corners) { self.style = style }

    public var body: some View {
        let line = contrast == .increased ? 3.0 : 2.0
        ZStack {
            outline.stroke(.black.opacity(contrast == .increased ? 0.7 : 0.4), style: StrokeStyle(lineWidth: line + 2.5, lineCap: .round))
            outline.stroke(.white, style: StrokeStyle(lineWidth: line, lineCap: .round))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var outline: ReticleShape { ReticleShape(style: style) }
}

private struct ReticleShape: Shape {
    let style: Reticle.Style

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let arm = min(rect.width, rect.height) * 0.22
        switch style {
        case .corners:
            for (corner, dx, dy) in [(CGPoint(x: rect.minX, y: rect.minY), 1.0, 1.0), (CGPoint(x: rect.maxX, y: rect.minY), -1, 1),
                                     (CGPoint(x: rect.maxX, y: rect.maxY), -1, -1), (CGPoint(x: rect.minX, y: rect.maxY), 1, -1)] {
                path.move(to: CGPoint(x: corner.x + dx * arm, y: corner.y))
                path.addLine(to: corner)
                path.addLine(to: CGPoint(x: corner.x, y: corner.y + dy * arm))
            }
        case .focus:
            path.addRect(rect)
            for (start, end) in [(CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.midX, y: rect.minY + arm * 0.4)),
                                 (CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.midX, y: rect.maxY - arm * 0.4)),
                                 (CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.minX + arm * 0.4, y: rect.midY)),
                                 (CGPoint(x: rect.maxX, y: rect.midY), CGPoint(x: rect.maxX - arm * 0.4, y: rect.midY))] {
                path.move(to: start)
                path.addLine(to: end)
            }
        case .target:
            path.addEllipse(in: rect.insetBy(dx: rect.width * 0.18, dy: rect.height * 0.18))
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.midY - arm * 0.5))
            path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.midY + arm * 0.5))
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX - arm * 0.5, y: rect.midY))
            path.move(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX + arm * 0.5, y: rect.midY))
        }
        return path
    }
}

// MARK: - Print status over a picture

/// A running print's readings, as the words to show. The caller formats them, so units and
/// region come from the person's settings.
public struct PrintReadout: Sendable {
    public var title: Text
    public var progress: Double
    public var layer: Text
    public var nozzle: Text
    public var bed: Text
    public var timeLeft: Text
    /// A state that isn't plain printing (Paused, Heating), said in words beside the title.
    public var state: Text?
    /// Paused: the progress bar takes the paused job color, and `state` says so in words.
    public var isPaused: Bool

    public init(title: Text, progress: Double, layer: Text, nozzle: Text, bed: Text, timeLeft: Text, state: Text? = nil,
                isPaused: Bool = false) {
        self.title = title
        self.progress = progress
        self.layer = layer
        self.nozzle = nozzle
        self.bed = bed
        self.timeLeft = timeLeft
        self.state = state
        self.isPaused = isPaused
    }
}

/// A print's status laid over its camera picture in one of the overlay treatments: the title
/// and progress at the top, the readings (layer, nozzle, bed, time left) under it. The camera's
/// recommended treatment is the default. Fill the picture with it as an overlay; it leaves the
/// middle of the picture, where the part is, clear.
public struct PrintStatusOverlay: View {
    private let readout: PrintReadout
    private let treatment: OverlayTreatment
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme

    public init(_ readout: PrintReadout, treatment: OverlayTreatment = OverlayMedia.camera.recommended) {
        self.readout = readout
        self.treatment = treatment
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            switch treatment {
            case .scrims: plain
            case .materialPanels: OverlayPanel { plain }.foregroundStyle(.primary)
            case .vibrantLabels: vibrant
            case .solidCapsules: capsules
            case .glassControls: glass
            case .outlinedReticles: outlined
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .top) {
            // Dark under every line of the readout at any text size, fading out below it.
            if treatment == .scrims {
                MediaScrim(.top, fade: Tokens.Spacing.xxl * 2).padding(.bottom, -Tokens.Spacing.xxl * 2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var readings: [(Text, String)] {
        [(readout.layer, "square.stack.3d.up"), (readout.nozzle, "flame"), (readout.bed, "square.split.bottomrightquarter"),
         (readout.timeLeft, "clock")]
    }

    /// The title, state and progress in a line; one under another at the accessibility sizes,
    /// where the title wraps instead of being cut.
    private var heading: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xxs))
                             : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
        return layout {
            readout.title.textRole(.header).font(.headline).lineLimit(stacked ? nil : 1)
            if let state = readout.state { state.textRole(.caption).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
            if !stacked { Spacer(minLength: Tokens.Spacing.s) }
            Text(readout.progress, format: .percent.precision(.fractionLength(0)))
                .textRole(.number).font(.headline).monospacedDigit()
        }
    }

    /// The four readings in a line, two lines of two where a line doesn't fit, and one under
    /// another at the accessibility sizes.
    private var row: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) { readingLabels }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Tokens.Spacing.m) { readingLabels }
                    Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.xs) {
                        GridRow { reading(0); reading(1) }
                        GridRow { reading(2); reading(3) }
                    }
                }
            }
        }
        .font(.caption.weight(.medium))
    }

    @ViewBuilder private var readingLabels: some View {
        ForEach(readings.indices, id: \.self) { reading($0) }
    }

    private func reading(_ index: Int) -> some View {
        Label { readings[index].0.textRole(.number).monospacedDigit() } icon: { Image(systemName: readings[index].1) }
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
            .fixedSize()
    }

    /// The bar in the job's color: in progress, or paused (rule 32).
    private var bar: some View {
        ProgressView(value: readout.progress)
            .tint(Color(readout.isPaused ? Tokens.Color.Job.paused : Tokens.Color.Job.inProgress))
            .accessibilityHidden(true)
    }

    /// White words for the scrim and the panel's own colors.
    private var plain: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            heading
            bar
            row.foregroundStyle(.secondary)
        }
        .foregroundStyle(treatment == .scrims ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .environment(\.colorScheme, treatment == .scrims ? .dark : colorScheme)
        .shadow(color: treatment == .scrims ? .black.opacity(0.4) : .clear, radius: 2, y: 1)
    }

    /// Vibrant words on the thinnest material: the hierarchical styles (`.primary`,
    /// `.secondary`) are what make words on a material vibrant.
    private var vibrant: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            heading.foregroundStyle(.primary)
            row.foregroundStyle(.secondary)
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: Tokens.Radius.m))
    }

    private var capsules: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            OverlayCapsule(Text("\(readout.title) · \(Text(readout.progress, format: .percent.precision(.fractionLength(0))))",
                                bundle: .module, comment: "Print status over the camera: the print's name and how far it is"))
            FlowLayout(spacing: Tokens.Spacing.xs, lineSpacing: Tokens.Spacing.xs) {
                ForEach(readings.indices, id: \.self) { index in
                    OverlayCapsule(readings[index].0, systemImage: readings[index].1)
                }
            }
        }
    }

    /// Readings in glass beside the glass controls; iOS frosts the glass with Reduce Transparency.
    private var glass: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                heading
                    .padding(.horizontal, Tokens.Spacing.m)
                    .padding(.vertical, Tokens.Spacing.s)
                    .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.l))
                row
                    .padding(.horizontal, Tokens.Spacing.m)
                    .padding(.vertical, Tokens.Spacing.s)
                    .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.l))
            }
        }
    }

    private var outlined: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            heading
            row
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.9), radius: 1)
        .shadow(color: .black.opacity(0.6), radius: 3)
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .overlay {
            ZStack {
                RoundedRectangle(cornerRadius: Tokens.Radius.l).strokeBorder(.black.opacity(0.45), lineWidth: 4)
                RoundedRectangle(cornerRadius: Tokens.Radius.l).strokeBorder(.white, lineWidth: contrast == .increased ? 2.5 : 1.5)
                    .padding(1)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

#Preview("Print status over the camera") {
    let readout = PrintReadout(title: Text(verbatim: "tower.3mf"), progress: 0.42, layer: Text(verbatim: "128/300"),
                               nozzle: Text(verbatim: "215 °C"), bed: Text(verbatim: "60 °C"), timeLeft: Text(verbatim: "1 h 12 min"))
    ScrollView {
        VStack {
            ForEach(OverlayTreatment.allCases) { treatment in
                PrintFeed(moment: 30)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .overlay(alignment: .top) { PrintStatusOverlay(readout, treatment: treatment) }
                    .overlay { Reticle(.corners).frame(width: 120, height: 120) }
                    .overlay(alignment: .bottom) { HStack { LiveMark(); InstructionCapsule(Text(verbatim: "Hold steady")) }.padding() }
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            }
        }
        .padding()
    }
}
