// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What SwiftUI offers over views and backgrounds besides glass: blur, geometry-driven
/// effects, Metal shaders, mesh gradients, shadows and compositing, and scroll transitions
/// (`docs/ui/gallery.md`). Each draws its effect over content picked from the five backdrops
/// (the Content control), since an effect has to be judged over real content (rule 33).
enum EffectsEntries {
    static let all: [GalleryEntry] = [blur, visualEffect, shaders, meshGradient, shadowsAndDepth, scrollTransitions]

    /// The five backdrops, by the names the Content control shows.
    static let backdrops: [(name: String, kind: BackdropKind)] = [
        ("Plain", .plain), ("Grouped", .grouped), ("Photo", .photo), ("Dark Photo", .darkPhoto), ("Busy Texture", .busyTexture),
    ]

    static func content(initial: String = "Photo") -> EntryControl {
        .choice("content", "Content", backdrops.map(\.name), initial: initial)
    }

    static let effect = EntryControl.toggle("effect", "Effect", true)

    static let blur = GalleryEntry(
        id: "native.blur", name: "Blur",
        summary: "Blurs a view's own content: a veil while loading, or calm behind floating controls.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("radius", "Radius"), Variant("opaque", "Opaque or Not"), Variant("under-glass", "Under Glass")],
        states: [.full, .loading],
        controls: [content(), effect, .count("radius", "Radius", 0...40, initial: 12), .textLength],
        rules: [1, 33, 41, 45],
        builtFrom: [".blur(radius:opaque:)", ".glassEffect(_:in:)", ".clipShape(_:)"],
        usedIn: ["Model page (a hero while it loads)", "Capture (behind the review controls)"],
        whenToUse: "Blurring a view's own content: a low-resolution preview while the real image loads, or a busy photo behind controls that have to read over it. `opaque: true` keeps the edges solid inside a clipped frame.",
        whenNotToUse: "To make a control or a bar look frosted: that's glass, and iOS draws it (rule 33). Never on text someone has to read, and never as the only cue that something's unavailable.",
        motion: "None of its own; animate the radius with `.paced` if it changes. With Reduce Motion the radius changes at once.",
        snippet: """
        hero
            .blur(radius: loading ? 20 : 0, opaque: true)
            .clipShape(.rect(cornerRadius: 20))
        """,
        stage: .inline(minHeight: 300), backdrop: .plain
    ) { context in
        BlurStage(context: context)
    }

    static let visualEffect = GalleryEntry(
        id: "native.visual-effect", name: "visualEffect",
        summary: "Scale, fade, offset or tint a view by where it is: in a scroll view, or on screen.",
        group: .glassAndOverlays, layer: .native, status: .needsReview,
        variants: [Variant("scroll", "By Scroll Position"), Variant("parallax", "Parallax Header"), Variant("geometry", "By Position")],
        states: [.full],
        controls: [content(), effect, .choice("strength", "Strength", ["Subtle", "Strong"]), .textLength],
        rules: [1, 38, 39, 41],
        builtFrom: [".visualEffect { content, proxy in … }", "GeometryProxy.frame(in: .scrollView)", "GeometryProxy.bounds(of:)",
                    ".coordinateSpace(.named(_:))", ".scaleEffect", ".opacity", ".offset", ".hueRotation"],
        usedIn: ["Not yet: Discover's hero (parallax, under review)"],
        whenToUse: "A change that explains where something is: a header that moves slower than the page, or a card that grows as it reaches the middle. `visualEffect` reads the view's geometry without changing its layout, so it costs no relayout.",
        whenNotToUse: "Rule 38 keeps custom motion off scrolling beyond the system's own, so every use is reviewed. Never for decoration, and never on text people read while it moves.",
        motion: "Follows the finger directly; there's no animation to slow. With Reduce Motion (or the Gallery's Motion switch) the effect is off and the content sits still.",
        snippet: """
        card
            .visualEffect { content, proxy in
                let frame = proxy.frame(in: .scrollView)
                let height = proxy.bounds(of: .scrollView)?.height ?? 0
                let distance = abs(frame.midY - height / 2) / max(height, 1)
                return content.scaleEffect(1 - distance * 0.2).opacity(1 - distance * 0.5)
            }
        """,
        stage: .inline(minHeight: 340), backdrop: .plain
    ) { context in
        VisualEffectStage(context: context)
    }

    static let shaders = GalleryEntry(
        id: "native.shaders", name: "Shaders",
        summary: "Metal shaders on a view: heat over a nozzle, printed layer lines, a ripple where you tap.",
        group: .glassAndOverlays, layer: .native, status: .needsReview,
        variants: [Variant("heat", "Heat Shimmer"), Variant("layers", "Layer Lines"), Variant("ripple", "Ripple on Tap")],
        states: [.full],
        controls: [content(), effect, .count("layer", "Layer height (pt)", 2...10, initial: 4), .toggle("wobble", "Layer wobble")],
        rules: [1, 32, 38, 39, 41],
        builtFrom: [".distortionEffect(_:maxSampleOffset:isEnabled:)", ".colorEffect(_:isEnabled:)",
                    ".layerEffect(_:maxSampleOffset:isEnabled:)", "ShaderLibrary", "[[ stitchable ]]", "SwiftUI::Layer",
                    "TimelineView(.animation)", ".onTapGesture(coordinateSpace:perform:)"],
        usedIn: ["Not yet: the live printer's heating state, the layer preview"],
        whenToUse: "A product effect that explains something: air shimmering over a nozzle that's hot, the layers a slice will print, a touch acknowledged on a canvas. `distortionEffect` moves pixels, `colorEffect` recolors them, `layerEffect` samples the whole layer.",
        whenNotToUse: "On controls or text, or where a symbol effect or a native transition says it. Never as the only sign of a state (rule 42): the nozzle's temperature is in words beside it.",
        motion: "Heat and wobble run on a timeline at the Gallery's speed; the ripple runs once per tap. With Reduce Motion the shaders draw a still frame and the ripple doesn't run.",
        snippet: """
        TimelineView(.animation) { timeline in
            nozzle
                .distortionEffect(ShaderLibrary.heatShimmer(.float(time), .float2(tip), .float(60), .float(4)),
                                  maxSampleOffset: CGSize(width: 4, height: 4))
        }
        """,
        stage: .inline(minHeight: 300), backdrop: .plain
    ) { context in
        ShadersStage(context: context)
    }

    static let meshGradient = GalleryEntry(
        id: "native.mesh-gradient", name: "MeshGradient",
        summary: "A grid of colors blended smoothly: a background that can drift.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("heat", "Heat"), Variant("drifting", "Drifting"), Variant("tint", "Tint Over Content")],
        states: [.full],
        controls: [content(), .count("grid", "Grid", 2...4, initial: 3), .toggle("smooth", "Smooth colors", true), .textLength],
        rules: [1, 32, 33, 39, 40, 41],
        builtFrom: ["MeshGradient(width:height:points:colors:smoothsColors:)", "SIMD2<Float>", ".paced(_:value:)",
                    ".background(_:in: .capsule)"],
        usedIn: ["Not yet: the Live Activity's heating background, Discover's banners"],
        whenToUse: "A background with a product color's character: the temperature scale behind a heating printer, a banner. Glass controls sit on it; text sits on a solid surface or a dark scrim capsule, never on the mesh alone.",
        whenNotToUse: "Behind body text, or as the accent (rule 32). Not on every screen: one mesh is a moment, several are noise.",
        motion: "Drifting moves the inner points slowly between two layouts with `.paced`, at the Gallery's speed. With Reduce Motion it stays still.",
        snippet: """
        MeshGradient(width: 3, height: 3, points: points, colors: heat)
            .paced(.forge(duration: Tokens.Motion.Duration.slow * 6), value: phase)
        """,
        stage: .inline(minHeight: 300), backdrop: .plain
    ) { context in
        MeshGradientStage(context: context)
    }

    static let shadowsAndDepth = GalleryEntry(
        id: "native.shadows-and-depth", name: "Shadows and depth",
        summary: "Shadows, and flattening a group before opacity, a shadow or Metal drawing.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("shadows", "Shadows"), Variant("compositing", "compositingGroup"), Variant("drawing", "drawingGroup")],
        states: [.full],
        controls: [content(initial: "Grouped"), .toggle("group", "Group", true), .count("items", "Items", 50...800, initial: 300),
                   .textLength],
        rules: [1, 33, 34, 41, 45],
        builtFrom: [".shadow(color:radius:x:y:)", ".compositingGroup()", ".drawingGroup()", ".opacity", "Canvas"],
        usedIn: ["Card previews (a lift while dragging)", "Layer preview (many shapes)"],
        whenToUse: "A small shadow to lift something being dragged; `compositingGroup` so overlapping parts fade or cast a shadow as one; `drawingGroup` to draw hundreds of plain shapes in one Metal pass.",
        whenNotToUse: "Shadows on resting cards (they're solid and flat, rule 34) or on glass (it has its own depth). `drawingGroup` around text that should stay sharp, or around views UIKit draws (they vanish inside it).",
        motion: "None of their own.",
        snippet: """
        ZStack { nozzleRing; bedRing }
            .compositingGroup()
            .opacity(0.6)
        """,
        stage: .inline(minHeight: 300), backdrop: .plain
    ) { context in
        ShadowsStage(context: context)
    }

    static let scrollTransitions = GalleryEntry(
        id: "native.scroll-transitions", name: "scrollTransition",
        summary: "Items fade, scale, turn or blur as they enter and leave a scroll view.",
        group: .glassAndOverlays, layer: .native, status: .needsReview,
        variants: [Variant("fade-scale", "Fade and Scale"), Variant("carousel", "Carousel"), Variant("blur", "Blur at the Edges")],
        states: [.full],
        controls: [content(initial: "Grouped"), effect, .choice("configuration", "Configuration", ["Interactive", "Animated"]),
                   .textLength],
        rules: [1, 38, 39, 41],
        builtFrom: [".scrollTransition(_:axis:transition:)", "ScrollTransitionPhase", ".scrollTargetBehavior(.viewAligned)",
                    ".scrollTargetLayout()", ".rotation3DEffect", ".blur(radius:)"],
        usedIn: ["Not yet: Discover's featured carousel (under review)"],
        whenToUse: "A carousel whose side items turn away, or a long list whose rows settle as they arrive: the effect says there's more beyond the edge.",
        whenNotToUse: "Rule 38: custom motion stays off scrolling beyond the system's own, so each use is reviewed. Never in lists people scan quickly (Library, settings), and never so strong it hides what's arriving.",
        motion: "Interactive follows the finger; Animated eases into place once the item crosses the edge. With Reduce Motion only the fade is left.",
        snippet: """
        ForEach(models) { model in
            ModelCard(model)
                .scrollTransition { content, phase in
                    content
                        .opacity(phase.isIdentity ? 1 : 0.4)
                        .scaleEffect(phase.isIdentity ? 1 : 0.9)
                }
        }
        """,
        stage: .inline(minHeight: 340), backdrop: .plain
    ) { context in
        ScrollTransitionsStage(context: context)
    }
}

// MARK: - Shared

extension EntryContext {
    /// The backdrop the Content control picked.
    fileprivate var contentBackdrop: BackdropKind {
        EffectsEntries.backdrops.first { $0.name == choice("content") }?.kind ?? .photo
    }

    fileprivate var effectOn: Bool { flag("effect") }
}

/// The frame every effect draws in: the content backdrop, clipped to a rounded panel. A panel
/// that `grows` takes `height` as its least, so content that reflows with the text size stays whole.
private struct EffectPanel<Content: View>: View {
    let kind: BackdropKind
    var height: CGFloat = 240
    var grows = false
    @ViewBuilder let content: Content

    var body: some View {
        panel
            .frame(maxWidth: 520)
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
    }

    @ViewBuilder private var panel: some View {
        if grows {
            content
                .frame(maxWidth: .infinity, minHeight: height)
                .background { Backdrop(kind) }
        } else {
            ZStack {
                Backdrop(kind)
                content
            }
            .frame(height: height)
        }
    }
}

/// The call that draws what's on screen, as a caption under it, on a material so it reads over
/// every backdrop (rule 33). Code never breaks inside a word: at the accessibility sizes, where
/// one name can be wider than the stage, it stays on one line that scrolls, as code does.
private struct CodeCaption: View {
    let code: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView(.horizontal) { text.lineLimit(1).fixedSize() }
                    .scrollIndicators(.hidden)
                    .environment(\.layoutDirection, .leftToRight)
            } else {
                text
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, Tokens.Spacing.s)
        .padding(.vertical, Tokens.Spacing.xxs)
        .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.s))
    }

    private var text: some View {
        Text(verbatim: code)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
    }
}

/// A solid card for a model: what content looks like on a page (rule 34).
private struct SampleCard: View {
    let model: Samples.Model
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // The tile goes above the words at the accessibility sizes, so a name never breaks mid-word.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                                                  : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        layout {
            IconTile(systemImage: model.systemImage, color: model.color)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name)).font(.headline)
                Text(verbatim: "\(model.material) · \(model.grams) g").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
        .accessibilityElement(children: .combine)
    }
}

/// A short label for over an effect or a picture. Each caller gives it its capsule: a dark scrim
/// by default, glass where glass is the point and stays legible (rule 33).
private struct OverlayLabel: View {
    let text: String
    var systemImage: String?

    var body: some View {
        Group {
            if let systemImage { Label(text, systemImage: systemImage) } else { Text(text) }
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
    }
}

/// Lays out side by side where there's room, else stacked.
private struct SideBySide<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.m) { content }.frame(minWidth: 460)
            VStack(spacing: Tokens.Spacing.m) { content }
        }
    }
}

// MARK: - Blur

private struct BlurStage: View {
    let context: EntryContext

    private var radius: CGFloat { context.effectOn ? CGFloat(context.count("radius")) : 0 }

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            if context.state == .loading {
                loading
            } else {
                switch context.variant {
                case "opaque": opaque
                case "under-glass": underGlass
                default: plain
                }
            }
        }
        .frame(maxWidth: 520)
        .paced(value: radius)
    }

    private var plain: some View {
        VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop) {
                SampleCard(model: Samples.models[0], context: context).frame(maxWidth: 260)
            }
            .blur(radius: radius)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(context.text("Blurred sample content")))
            CodeCaption(code: ".blur(radius: \(Int(radius)))")
        }
    }

    private var opaque: some View {
        SideBySide {
            ForEach([false, true], id: \.self) { isOpaque in
                VStack(spacing: Tokens.Spacing.s) {
                    Backdrop(context.contentBackdrop)
                        .blur(radius: radius, opaque: isOpaque)
                        .frame(height: 180)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                        .accessibilityHidden(true)
                    CodeCaption(code: ".blur(radius: \(Int(radius)), opaque: \(isOpaque))")
                }
            }
        }
    }

    /// Glass reads over anything, but over a busy photo it reads better still when the photo
    /// behind it is blurred first.
    private var underGlass: some View {
        VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop) {
                HStack(spacing: 0) {
                    Color.clear
                    Backdrop(context.contentBackdrop).blur(radius: radius, opaque: true).clipped()
                }
                .accessibilityHidden(true)
                HStack {
                    OverlayLabel(text: context.text("Sharp"), systemImage: "camera.aperture")
                        .glassEffect(.regular, in: .capsule)
                        .frame(maxWidth: .infinity)
                    OverlayLabel(text: context.text("Blurred"), systemImage: "drop.halffull")
                        .glassEffect(.regular, in: .capsule)
                        .frame(maxWidth: .infinity)
                }
            }
            CodeCaption(code: "photo.blur(radius: \(Int(radius)), opaque: true) + .glassEffect()")
        }
    }

    private var loading: some View {
        VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop) {
                SampleCard(model: Samples.models[0], context: context).frame(maxWidth: 260)
            }
            .blur(radius: 20, opaque: true)
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .overlay {
                ProgressView()
                    .controlSize(.large)
                    .padding(Tokens.Spacing.l)
                    .glassEffect(.regular, in: .circle)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(context.text("Loading the model")))
            CodeCaption(code: ".blur(radius: 20, opaque: true) while loading")
        }
    }
}

// MARK: - visualEffect

private struct VisualEffectStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion

    /// 0 turns the effect off: the Effect control, or Reduce Motion (rule 39).
    private var strength: Double {
        guard context.effectOn, !motion.reduced else { return 0 }
        return context.choice("strength") == "Strong" ? 1 : 0.5
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            switch context.variant {
            case "parallax": parallax
            case "geometry": geometry
            default: scroll
            }
        }
        .frame(maxWidth: 520)
    }

    private var scroll: some View {
        let strength = strength
        return VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop, height: 300) {
                ScrollView {
                    VStack(spacing: Tokens.Spacing.s) {
                        ForEach(Samples.models) { model in
                            SampleCard(model: model, context: context)
                                .visualEffect { content, proxy in
                                    let frame = proxy.frame(in: .scrollView(axis: .vertical))
                                    let height = proxy.bounds(of: .scrollView(axis: .vertical))?.height ?? 0
                                    let distance = min(1, abs(frame.midY - height / 2) / max(height / 2, 1))
                                    return content
                                        .scaleEffect(1 - distance * 0.2 * strength)
                                        .opacity(1 - distance * 0.6 * strength)
                                }
                        }
                    }
                    .padding(Tokens.Spacing.l)
                }
                .accessibilityIdentifier(context.id("scroll"))
            }
            CodeCaption(code: ".visualEffect { $0.scaleEffect(…).opacity(…) } by frame(in: .scrollView)")
        }
    }

    private var parallax: some View {
        let strength = strength
        return VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: .plain, height: 300) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                        Backdrop(context.contentBackdrop)
                            .frame(height: 220)
                            .visualEffect { content, proxy in
                                let minY = proxy.frame(in: .scrollView(axis: .vertical)).minY
                                return content.offset(y: -minY * 0.5 * strength)
                            }
                            .clipped()
                            .accessibilityHidden(true)
                        Text(context.text("Benchy", long: "Benchy, the classic calibration boat")).font(.title2.bold())
                            .padding(.horizontal, Tokens.Spacing.l)
                        ForEach(0..<6, id: \.self) { line in
                            Text(context.text("A sample paragraph about the model, its settings and its prints."))
                                .foregroundStyle(line.isMultiple(of: 2) ? .primary : .secondary)
                                .padding(.horizontal, Tokens.Spacing.l)
                        }
                    }
                    .padding(.bottom, Tokens.Spacing.l)
                }
                .accessibilityIdentifier(context.id("parallax"))
            }
            CodeCaption(code: "hero.visualEffect { $0.offset(y: -minY * 0.5) }")
        }
    }

    private var geometry: some View {
        let strength = strength
        return VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop, height: 260) {
                FlowLayout(spacing: Tokens.Spacing.s) {
                    ForEach(Samples.models) { model in
                        // The fill's hue turns and the words stay dark, so they read on every hue.
                        Label(context.text(model.name), systemImage: model.systemImage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, Tokens.Spacing.m)
                            .padding(.vertical, Tokens.Spacing.s)
                            .background {
                                Capsule()
                                    .fill(Color(Tokens.GCode.Feature.outerWall))
                                    .visualEffect { content, proxy in
                                        let frame = proxy.frame(in: .named("effects.panel"))
                                        let width = proxy.bounds(of: .named("effects.panel"))?.width ?? 1
                                        return content.hueRotation(.degrees(frame.midX / max(width, 1) * 220 * strength))
                                    }
                            }
                            .visualEffect { content, proxy in
                                let frame = proxy.frame(in: .named("effects.panel"))
                                let width = proxy.bounds(of: .named("effects.panel"))?.width ?? 1
                                return content.rotationEffect(.degrees((frame.midX / max(width, 1) - 0.5) * 10 * strength))
                            }
                    }
                }
                .padding(Tokens.Spacing.l)
                .coordinateSpace(.named("effects.panel"))
            }
            CodeCaption(code: ".visualEffect { $0.hueRotation(by frame(in: .named(…)).midX) }")
        }
    }
}

// MARK: - Shaders

private struct ShadersStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var start = Date.now
    @State private var ripple: (origin: CGPoint, date: Date)?

    /// Cards, snapshots and Reduce Motion draw one still frame.
    private var still: Bool { isThumbnail || isSnapshot || motion.reduced || motion.speed == 0 }
    private static let stillTime = 1.3
    private static let rippleDuration = 1.6
    private static let snapshotRipple = 0.35
    /// The shaders are compiled into the app's default Metal library, which a build without
    /// Xcode's Metal Toolchain doesn't have; then the effects stay off and the stage says why.
    private static let libraryCompiled = Bundle.main.url(forResource: "default", withExtension: "metallib") != nil
    private var on: Bool { context.effectOn && Self.libraryCompiled }

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            TimelineView(.animation(minimumInterval: nil, paused: still && ripple == nil)) { timeline in
                let time = still ? Self.stillTime : timeline.date.timeIntervalSince(start) * motion.speed
                switch context.variant {
                case "layers": layers(time: time)
                case "ripple": rippleView(now: timeline.date)
                default: heat(time: time)
                }
            }
            CodeCaption(code: caption)
            if !Self.libraryCompiled {
                Label(context.text("Shader effects are off until the Metal Toolchain is set up for the Gallery's build."),
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(context.id("no-shaders"))
            }
        }
        .frame(maxWidth: 520)
    }

    private var caption: String {
        switch context.variant {
        case "layers": context.flag("wobble") ? ".colorEffect(layerLines) + .distortionEffect(layerWobble)" : ".colorEffect(ShaderLibrary.layerLines(…))"
        case "ripple": ".layerEffect(ShaderLibrary.ripple(…)) on tap"
        default: ".distortionEffect(ShaderLibrary.heatShimmer(…))"
        }
    }

    private func heat(time: Double) -> some View {
        let on = on
        return EffectPanel(kind: context.contentBackdrop) {
            Nozzle().offset(y: -Tokens.Spacing.xl)
        }
        .visualEffect { content, proxy in
            let tip = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2 + 6)
            return content.distortionEffect(
                ShaderLibrary.heatShimmer(.float(time), .float2(tip), .float(70), .float(5)),
                maxSampleOffset: CGSize(width: 5, height: 5), isEnabled: on)
        }
        .overlay(alignment: .bottomLeading) {
            OverlayLabel(text: context.text("Nozzle 215 °C"), systemImage: "flame.fill").mediaScrim().padding(Tokens.Spacing.m)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text("A hot nozzle, with the air shimmering over it. Nozzle 215 °C.")))
    }

    private func layers(time: Double) -> some View {
        let on = on
        let height = Float(context.count("layer"))
        let wobble = context.flag("wobble") && on
        return EffectPanel(kind: context.contentBackdrop) {
            Image(systemName: "sailboat.fill")
                .resizable()
                .scaledToFit()
                .frame(height: 170)
                .foregroundStyle(Color(Tokens.GCode.Feature.outerWall))
                .colorEffect(ShaderLibrary.layerLines(.float(height), .float(0.6)), isEnabled: on)
                .distortionEffect(ShaderLibrary.layerWobble(.float(height), .float(2), .float(time)),
                                  maxSampleOffset: CGSize(width: 2, height: 0), isEnabled: wobble)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text("A model drawn as printed layers")))
    }

    private func rippleView(now: Date) -> some View {
        // A snapshot holds the ripple part-way out, whenever its frame is drawn.
        let elapsed = isSnapshot && ripple != nil ? Self.snapshotRipple
            : ripple.map { now.timeIntervalSince($0.date) * max(motion.speed, 0.01) } ?? 0
        let origin = ripple?.origin ?? .zero
        let running = ripple != nil && elapsed < Self.rippleDuration && on
        return EffectPanel(kind: context.contentBackdrop) {
            SampleCard(model: Samples.models[1], context: context).frame(maxWidth: 280)
        }
        .layerEffect(ShaderLibrary.ripple(.float2(origin), .float(elapsed), .float(10), .float(18), .float(520), .float(2.2)),
                     maxSampleOffset: CGSize(width: 10, height: 10), isEnabled: running)
        .overlay(alignment: .bottom) {
            OverlayLabel(text: context.text("Tap anywhere"), systemImage: "hand.tap").mediaScrim().padding(Tokens.Spacing.m)
                .allowsHitTesting(false)
        }
        .onTapGesture(coordinateSpace: .local) { location in
            guard !motion.reduced, motion.speed > 0 else { return }
            ripple = (location, .now)
        }
        .onChange(of: running) { _, isRunning in if !isRunning, elapsed >= Self.rippleDuration { ripple = nil } }
        .sensoryFeedback(.impact(weight: .light), trigger: ripple?.date)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text("A card that ripples where you tap it")))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(context.id("ripple"))
        .onAppear {
            // The stage and snapshots show one ripple part-way out from the middle.
            if isSnapshot { ripple = (CGPoint(x: 260, y: 120), Date.now) }
        }
    }
}

/// A hotend nozzle, drawn from shapes: the heater block, the brass nozzle and its glowing tip.
private struct Nozzle: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: Tokens.Radius.s)
                .fill(LinearGradient(colors: [Color(white: 0.78), Color(white: 0.52)], startPoint: .top, endPoint: .bottom))
                .frame(width: 96, height: 56)
            Rectangle()
                .fill(Color(white: 0.6))
                .frame(width: 30, height: 10)
            NozzleCone()
                .fill(LinearGradient(colors: [Color(red: 0.86, green: 0.69, blue: 0.33), Color(red: 0.62, green: 0.45, blue: 0.16)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: 40, height: 30)
        }
        .overlay(alignment: .bottom) {
            Circle()
                .fill(RadialGradient(colors: [Color(Tokens.Brand.Temperature.stop4), .clear], center: .center,
                                     startRadius: 0, endRadius: 22))
                .frame(width: 44, height: 44)
                .offset(y: 22)
                .blendMode(.screen)
        }
    }
}

private struct NozzleCone: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX + rect.width * 0.12, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX - rect.width * 0.12, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - MeshGradient

private struct MeshGradientStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var phase = false

    private var size: Int { context.count("grid") }
    private static let drift = Tokens.Motion.Duration.slow * 6

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            switch context.variant {
            case "tint": tint
            default: filled
            }
            CodeCaption(code: "MeshGradient(width: \(size), height: \(size), …)")
        }
        .frame(maxWidth: 520)
        .task(id: context.variant) {
            guard context.variant == "drifting", !isThumbnail, !isSnapshot else { return }
            while !Task.isCancelled {
                guard !motion.reduced, motion.speed > 0 else { return }
                try? await Task.sleep(for: .seconds(motion.duration(Self.drift)))
                phase.toggle()
            }
        }
    }

    private var filled: some View {
        mesh(colors: Self.heat, moving: context.variant == "drifting")
            .frame(height: 240)
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .overlay(alignment: .bottomLeading) {
                OverlayLabel(text: context.text("Heating · 180 °C"), systemImage: "flame.fill").mediaScrim()
                    .padding(Tokens.Spacing.m)
            }
            .frame(maxWidth: 520)
            .accessibilityElement(children: .combine)
    }

    private var tint: some View {
        EffectPanel(kind: context.contentBackdrop) {
            mesh(colors: Self.heat.map { $0.opacity(0.55) }, moving: false, fade: true)
            Button(context.text("Preview"), systemImage: "eye") {}
                .buttonStyle(.glass)
                .controlSize(.large)
        }
    }

    private func mesh(colors palette: [Color], moving: Bool, fade: Bool = false) -> some View {
        let n = size
        var points: [SIMD2<Float>] = []
        var colors: [Color] = []
        for row in 0..<n {
            for column in 0..<n {
                var x = Float(column) / Float(n - 1)
                var y = Float(row) / Float(n - 1)
                let inner = row > 0 && row < n - 1 && column > 0 && column < n - 1
                if inner {
                    let shift: Float = moving && phase ? 0.16 : -0.06
                    x += shift * (column.isMultiple(of: 2) ? 1 : -1)
                    y -= shift * (row.isMultiple(of: 2) ? -1 : 1)
                }
                points.append(SIMD2(x, y))
                let index = (row * n + column + (moving && phase ? 1 : 0)) % palette.count
                colors.append(fade && row == 0 ? .clear : palette[index])
            }
        }
        return MeshGradient(width: n, height: n, points: points, colors: colors, smoothsColors: context.flag("smooth"))
            .paced(.forge(duration: Self.drift), value: phase)
            .accessibilityHidden(true)
    }

    private static let heat: [Color] = [
        Color(Tokens.Brand.Temperature.stop1), Color(Tokens.Brand.Temperature.stop2), Color(Tokens.Brand.Temperature.stop3),
        Color(Tokens.Brand.Temperature.stop4), Color(Tokens.Brand.Temperature.stop3), Color(Tokens.Brand.Temperature.stop2),
        Color(Tokens.Brand.emberGlow),
    ]
}

// MARK: - Shadows and depth

private struct ShadowsStage: View {
    let context: EntryContext
    private var grouped: Bool { context.flag("group") }

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            switch context.variant {
            case "compositing": compositing
            case "drawing": drawing
            default: shadows
            }
        }
        .frame(maxWidth: 520)
    }

    private var shadows: some View {
        VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop, height: 260, grows: true) {
                VStack(spacing: Tokens.Spacing.l) {
                    card(context.text("None"), radius: 0, y: 0)
                    card(context.text("Small"), radius: Tokens.Spacing.xs, y: Tokens.Spacing.xxs)
                    card(context.text("Lifted, while dragging"), radius: Tokens.Spacing.m, y: Tokens.Spacing.s)
                }
                .padding(Tokens.Spacing.l)
            }
            CodeCaption(code: ".shadow(color: .black.opacity(0.2), radius: r, y: y)")
        }
    }

    private func card(_ title: String, radius: CGFloat, y: CGFloat) -> some View {
        let name = Text(title).font(.headline)
        let value = Text(verbatim: "radius \(Int(radius))").font(.caption.monospaced()).foregroundStyle(.secondary)
        return ViewThatFits(in: .horizontal) {
            HStack { name; Spacer(); value }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) { name; value }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
        .shadow(color: .black.opacity(radius > 0 ? 0.2 : 0), radius: radius, y: y)
    }

    private var compositing: some View {
        VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop, height: 240) {
                HStack(spacing: Tokens.Spacing.xxl) {
                    rings(grouped: false)
                    rings(grouped: grouped)
                }
            }
            HStack {
                CodeCaption(code: ".opacity(0.6)").frame(maxWidth: .infinity)
                CodeCaption(code: grouped ? ".compositingGroup().opacity(0.6)" : ".opacity(0.6)").frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder private func rings(grouped: Bool) -> some View {
        let shapes = ZStack {
            Circle().fill(Color(Tokens.Brand.Temperature.stop4)).frame(width: 90, height: 90).offset(x: -24)
            Circle().fill(Color(Tokens.Brand.Temperature.stop2)).frame(width: 90, height: 90).offset(x: 24)
        }
        if grouped {
            shapes.compositingGroup().opacity(0.6).shadow(color: .black.opacity(0.3), radius: Tokens.Spacing.s, y: Tokens.Spacing.xs)
                .accessibilityHidden(true)
        } else {
            shapes.opacity(0.6).shadow(color: .black.opacity(0.3), radius: Tokens.Spacing.s, y: Tokens.Spacing.xs)
                .accessibilityHidden(true)
        }
    }

    private var drawing: some View {
        let count = context.count("items")
        let colors = Tokens.GCode.Gradient.all.map { Color($0) }
        let beads = ZStack(alignment: .topLeading) {
            ForEach(0..<count, id: \.self) { index in
                let column = index % 20
                let row = index / 20
                Capsule()
                    .fill(colors[(row + column / 4) % colors.count])
                    .frame(width: 18, height: 6)
                    .offset(x: Double(column) * 21 + (row.isMultiple(of: 2) ? 0 : 6), y: Double(row) * 6)
                    .opacity(0.85)
            }
        }
        .frame(width: 20 * 21 + 6, height: 230, alignment: .topLeading)
        .clipped()
        return VStack(spacing: Tokens.Spacing.s) {
            EffectPanel(kind: context.contentBackdrop, height: 240) {
                // An overlay, so the shapes' own width never widens the page; the panel clips them.
                Color.clear.overlay {
                    Group {
                        if grouped { beads.drawingGroup() } else { beads }
                    }
                    .scaleEffect(0.85)
                }
                .accessibilityHidden(true)
            }
            CodeCaption(code: grouped ? "\(count) shapes, .drawingGroup()" : "\(count) shapes, one layer each")
        }
    }
}

// MARK: - Scroll transitions

private struct ScrollTransitionsStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion

    private var configuration: ScrollTransitionConfiguration {
        context.choice("configuration") == "Animated" ? .animated : .interactive
    }

    /// Off, or only the fade with Reduce Motion (rule 39).
    private var on: Bool { context.effectOn }
    private var movesToo: Bool { context.effectOn && !motion.reduced }

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            switch context.variant {
            case "carousel": carousel
            default: list
            }
            CodeCaption(code: caption)
        }
        .frame(maxWidth: 520)
    }

    private var caption: String {
        switch context.variant {
        case "carousel": ".scrollTransition(axis: .horizontal) { $0.rotation3DEffect(…) }"
        case "blur": ".scrollTransition { $0.blur(radius: phase.isIdentity ? 0 : 6) }"
        default: ".scrollTransition { $0.opacity(…).scaleEffect(…) }"
        }
    }

    private var list: some View {
        let on = on
        let movesToo = movesToo
        let blurs = context.variant == "blur"
        return EffectPanel(kind: context.contentBackdrop, height: 300) {
            ScrollView {
                VStack(spacing: Tokens.Spacing.s) {
                    ForEach(Samples.models + Samples.models.reversed()) { model in
                        SampleCard(model: model, context: context)
                            .scrollTransition(configuration) { content, phase in
                                content
                                    .opacity(on && !phase.isIdentity ? 0.35 : 1)
                                    .scaleEffect(movesToo && !blurs && !phase.isIdentity ? 0.9 : 1)
                                    .blur(radius: movesToo && blurs && !phase.isIdentity ? 6 : 0)
                            }
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .accessibilityIdentifier(context.id("list"))
        }
    }

    private var carousel: some View {
        let on = on
        let movesToo = movesToo
        return EffectPanel(kind: context.contentBackdrop, height: 260) {
            ScrollView(.horizontal) {
                HStack(spacing: Tokens.Spacing.m) {
                    ForEach(Samples.models) { model in
                        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                            IconTile(systemImage: model.systemImage, color: model.color)
                            Spacer()
                            Text(context.text(model.name)).font(.headline)
                            Text(verbatim: model.license).font(.caption).foregroundStyle(.secondary)
                        }
                        .inCard()
                        .frame(width: 180, height: 200)
                        .accessibilityElement(children: .combine)
                        .scrollTransition(configuration, axis: .horizontal) { content, phase in
                            content
                                .opacity(on ? 1 - abs(phase.value) * 0.5 : 1)
                                .rotation3DEffect(.degrees(movesToo ? phase.value * -28 : 0), axis: (x: 0, y: 1, z: 0))
                                .scaleEffect(movesToo ? 1 - abs(phase.value) * 0.12 : 1)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Tokens.Spacing.xl)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .accessibilityIdentifier(context.id("carousel"))
        }
    }
}
