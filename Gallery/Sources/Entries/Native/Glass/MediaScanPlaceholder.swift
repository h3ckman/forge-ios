// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension MediaAndCaptureEntries {
    static let scanPlaceholder = GalleryEntry(
        id: "native.scan-placeholder", name: "Document and scan placeholders",
        summary: "Stand-ins for the document camera and Object Capture, with coaching and progress.",
        group: .mediaAndCapture, layer: .native,
        variants: [Variant("object", "Object Capture"), Variant("document", "Document camera"),
                   Variant("building", "Building the model")],
        states: [.full, .loading, .error],
        controls: [.textLength,
                   .choice("step", "Scan step", ["Ready", "Detecting", "Capturing", "Pass done"], initial: "Capturing"),
                   .choice("coaching", "Coaching", ["Walk slowly", "Move closer", "Slow down", "More light"]),
                   .count("coverage", "Coverage %", 0...100, initial: 64),
                   .count("pages", "Pages", 0...12, initial: 3)],
        rules: [1, 22, 24, 26, 33, 39, 42, 43],
        builtFrom: ["GlassEffectContainer", ".background(_:in: .capsule)", ".glassEffect(.regular, in: .capsule)",
                    ".glassEffectID(_:in:)", ".buttonStyle(.glassProminent)", ".tint(.accentFill)", ".buttonStyle(.glass)", "Button(role: .close)",
                    ".sensoryFeedback(_:trigger:condition:)", "ProgressView(value:)", ".accessibilityLabel(_:)", "ContentUnavailableView"],
        usedIn: ["Create › Scan", "Project › Add Drawing"],
        whenToUse: "Laying out and reviewing the screens around Apple's scanners without a camera: the floating controls, the one coaching line, the coverage dial, the page strip and the progress while the model builds. In the app, Object Capture's and VisionKit's own views take the place of the drawn feed.",
        whenNotToUse: "Never as a fake camera in the app. Don't redraw the system's reticle, box or dial in the real flow: they come with ObjectCaptureView. One coaching line at a time, never a list.",
        motion: "The coaching capsule swaps its words in place; Continue, Start and Finish morph into each other; the dial fills tick by tick; captured pages drop into the strip. With Reduce Motion they change at once, and the dial still fills.",
        snippet: """
        VStack {
            Text(coaching)
                .padding()
                .background(.black.opacity(0.7), in: .capsule)
                .environment(\\.colorScheme, .dark)
            Spacer()
            GlassEffectContainer {
                Button("Start Capturing") { session.startCapturing() }
                    .buttonStyle(.glassProminent).tint(.accentFill)
                    .glassEffectID("action", in: namespace)
            }
        }
        """,
        stage: .screen, backdrop: .darkPhoto
    ) { context in
        ScanPlaceholderStage(context: context)
    }
}

private struct ScanPlaceholderStage: View {
    let context: EntryContext

    var body: some View {
        ZStack {
            Backdrop(context.variant == "document" ? .busyTexture : .darkPhoto)
                .ignoresSafeArea()
                .blur(radius: context.state == .full && context.variant != "building" ? 0 : Tokens.Spacing.xl)
                .overlay { if context.variant == "document" { Color.black.opacity(0.45).ignoresSafeArea() } }
            switch context.state {
            case .loading:
                VStack(spacing: Tokens.Spacing.m) {
                    ProgressView().controlSize(.large).tint(.white)
                    Text(context.text("Starting the camera…")).font(.subheadline.weight(.semibold))
                }
                .environment(\.colorScheme, .dark)
            case .error:
                ContentUnavailableView {
                    Label(context.text("Scanning needs a LiDAR camera"), systemImage: "cube.transparent")
                } description: {
                    Text(context.text("This iPhone can't capture objects. Import photos from a scan made elsewhere, or a finished model.",
                                      long: "This iPhone has no LiDAR camera, so it can't capture objects. Import photos of a scan made on another device, or a finished model."))
                } actions: {
                    Button(context.text("Import from Files"), systemImage: "folder") {}
                        .foregroundStyle(.white)
                        .buttonStyle(.glass)
                        .accessibilityIdentifier(context.id("import"))
                }
                .environment(\.colorScheme, .dark)
            default:
                switch context.variant {
                case "document": DocumentCameraSample(context: context)
                case "building": BuildingModelSample(context: context)
                default: ObjectCaptureSample(context: context)
                }
            }
        }
    }
}

/// The one coaching line over the camera: words, not only a color or a drawing (rule 42), on a
/// dark scrim so they read over any picture (rule 33).
private struct CoachingCapsule: View {
    let context: EntryContext
    let text: String
    let systemImage: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .contentTransition(.opacity)
            .padding(.horizontal, Tokens.Spacing.l)
            .padding(.vertical, Tokens.Spacing.s)
            .mediaScrim()
            .padding(.horizontal, Tokens.Spacing.l)
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityIdentifier(context.id("coaching"))
    }
}

private enum ScanStep: String, CaseIterable {
    case ready = "Ready", detecting = "Detecting", capturing = "Capturing", passDone = "Pass done"
}

/// Object Capture's flow without the camera: a reticle when ready, a box round the object
/// while detecting, a dial of ticks while capturing, and Review, Flip and Finish after a pass.
private struct ObjectCaptureSample: View {
    let context: EntryContext
    @State private var step: ScanStep = .capturing
    @State private var coverage = 0.64
    @Namespace private var glass

    private var coaching: (String, String) {
        switch step {
        case .ready: return ("Point the camera at the object", "viewfinder")
        case .detecting: return ("Drag the box to fit the object", "cube.transparent")
        case .passDone: return ("Pass complete. Flip it to scan the bottom", "checkmark.circle")
        case .capturing:
            switch context.choice("coaching") {
            case "Move closer": return ("Move closer", "arrow.down.forward.and.arrow.up.backward")
            case "Slow down": return ("Slow down", "tortoise")
            case "More light": return ("Find more light", "sun.max")
            default: return ("Walk slowly around the object", "figure.walk")
            }
        }
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            HStack {
                Button(role: .close) {}
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.white)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .accessibilityLabel(Text(context.text("Cancel")))
                    .accessibilityIdentifier(context.id("cancel"))
                Spacer()
                Text(context.text("Pass 1 of 3"))
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, Tokens.Spacing.m)
                    .padding(.vertical, Tokens.Spacing.s)
                    .mediaScrim()
            }
            CoachingCapsule(context: context, text: context.text(coaching.0), systemImage: coaching.1)
            Spacer(minLength: Tokens.Spacing.l)
            centerPiece
            Spacer(minLength: Tokens.Spacing.l)
            actions
        }
        .padding(Tokens.Spacing.l)
        .environment(\.colorScheme, .dark)
        .paced(.forge(), value: step, moves: true)
        .paced(.forge(), value: coverage)
        .sensoryFeedback(.success, trigger: step) { _, new in new == .passDone }
        .onAppear { sync() }
        .onChange(of: "\(context.choice("step")) \(context.count("coverage"))") { sync() }
    }

    private func sync() {
        step = ScanStep(rawValue: context.choice("step")) ?? .capturing
        coverage = step == .passDone ? 1 : Double(context.count("coverage")) / 100
    }

    @ViewBuilder private var centerPiece: some View {
        switch step {
        case .ready:
            Image(systemName: "plus.viewfinder")
                .font(.system(.largeTitle).weight(.ultraLight))
                .imageScale(.large)
                .foregroundStyle(.white)
                .accessibilityLabel(Text(context.text("Reticle")))
        case .detecting:
            BoundingBox()
                .stroke(.white, style: StrokeStyle(lineWidth: Tokens.Spacing.xxs, lineJoin: .round))
                .frame(width: Tokens.Spacing.xxxl * 4, height: Tokens.Spacing.xxxl * 3.4)
                .accessibilityLabel(Text(context.text("Box around the object")))
        case .capturing, .passDone:
            CoverageDial(progress: coverage)
                .frame(width: Tokens.Spacing.xxxl * 5, height: Tokens.Spacing.xxxl * 5)
                .overlay {
                    Text(verbatim: coverage.formatted(.percent.precision(.fractionLength(0))))
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: coverage))
                        .foregroundStyle(.white)
                }
                .accessibilityElement()
                .accessibilityLabel(Text(context.text("Coverage")))
                .accessibilityValue(Text(coverage.formatted(.percent.precision(.fractionLength(0)))))
                .accessibilityIdentifier(context.id("dial"))
        }
    }

    private var actions: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            HStack(spacing: Tokens.Spacing.m) {
                switch step {
                case .ready:
                    action("Continue", prominent: true) { step = .detecting }
                case .detecting:
                    action("Start Capturing", prominent: true) { step = .capturing }
                case .capturing:
                    action("Pause", prominent: false) {}
                    action("Take Photo", prominent: true) { coverage = min(1, coverage + 0.12); if coverage >= 1 { step = .passDone } }
                case .passDone:
                    action("Review", prominent: false) {}
                    action("Flip", prominent: false) { step = .capturing; coverage = 0 }
                    action("Finish", prominent: true) {}
                }
            }
        }
    }

    private func action(_ title: String, prominent: Bool, perform: @escaping () -> Void) -> some View {
        Group {
            if prominent {
                Button(context.text(title), action: perform).buttonStyle(.glassProminent).tint(.accentFill)
            } else {
                Button(context.text(title), action: perform)
                    .foregroundStyle(.white)
                    .buttonStyle(.glass)
            }
        }
        .controlSize(.large)
        .glassEffectID(title, in: glass)
        .accessibilityIdentifier(context.id(title.lowercased().replacingOccurrences(of: " ", with: "-")))
    }
}

/// A box drawn in perspective round where the object sits.
private struct BoundingBox: Shape {
    func path(in rect: CGRect) -> Path {
        let depth = rect.height * 0.28
        let front = CGRect(x: rect.minX, y: rect.minY + depth, width: rect.width * 0.8, height: rect.height - depth)
        let back = front.offsetBy(dx: rect.width * 0.2, dy: -depth)
        var path = Path()
        path.addRect(front)
        path.addRect(back)
        for (a, b) in [(CGPoint(x: front.minX, y: front.minY), CGPoint(x: back.minX, y: back.minY)),
                       (CGPoint(x: front.maxX, y: front.minY), CGPoint(x: back.maxX, y: back.minY)),
                       (CGPoint(x: front.minX, y: front.maxY), CGPoint(x: back.minX, y: back.maxY)),
                       (CGPoint(x: front.maxX, y: front.maxY), CGPoint(x: back.maxX, y: back.maxY))] {
            path.move(to: a)
            path.addLine(to: b)
        }
        return path
    }
}

/// A ring of ticks that fill as the object is covered: our stand-in for the system's dial.
private struct CoverageDial: View {
    let progress: Double
    private let ticks = 72

    var body: some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2
            ZStack {
                ForEach(0..<ticks, id: \.self) { index in
                    let filled = Double(index) / Double(ticks) < progress
                    Capsule()
                        .fill(filled ? Color(Tokens.Brand.emberGlow) : .white.opacity(0.3))
                        .frame(width: Tokens.Spacing.xxs + 1, height: filled ? Tokens.Spacing.l : Tokens.Spacing.m)
                        .offset(y: -radius + Tokens.Spacing.l)
                        .rotationEffect(.degrees(Double(index) / Double(ticks) * 360))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }
}

/// The document camera without the camera: a page outlined on the desk, Auto or Manual, the
/// shutter, and the strip of pages taken with Save and the count.
private struct DocumentCameraSample: View {
    let context: EntryContext
    @State private var pages = 3
    @State private var auto = true
    @State private var flash = false

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            HStack {
                Button(context.text("Cancel")) {}
                    .buttonStyle(.glass)
                    .accessibilityIdentifier(context.id("cancel"))
                Spacer()
                Button(context.text(flash ? "Flash on" : "Flash off"), systemImage: flash ? "bolt.fill" : "bolt.slash.fill") {
                    flash.toggle()
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(flash ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityIdentifier(context.id("flash"))
                Button(context.text(auto ? "Auto" : "Manual")) { auto.toggle() }
                    .buttonStyle(.glass)
                    .accessibilityIdentifier(context.id("auto"))
            }
            .foregroundStyle(.white)
            .controlSize(.large)
            CoachingCapsule(context: context,
                            text: context.text(auto ? "Hold steady. Capturing when the page is still" : "Line up the page, then take the photo"),
                            systemImage: auto ? "hand.raised" : "camera")
            Spacer(minLength: Tokens.Spacing.m)
            page
            Spacer(minLength: Tokens.Spacing.m)
            HStack {
                strip
                Spacer()
                Button(context.text("Save (\(pages))"), systemImage: "checkmark") {}
                    .buttonStyle(.glassProminent).tint(.accentFill)
                    .controlSize(.large)
                    .disabled(pages == 0)
                    .accessibilityIdentifier(context.id("save"))
            }
            Button {
                pages = min(12, pages + 1)
            } label: {
                Circle()
                    .fill(.white)
                    .padding(Tokens.Spacing.s)
                    .frame(width: Tokens.Size.hitTarget * 1.75, height: Tokens.Size.hitTarget * 1.75)
            }
            .buttonStyle(.plain)
            .glassEffect(.clear.interactive(), in: .circle)
            .accessibilityLabel(Text(context.text("Take photo of page \(pages + 1)")))
            .accessibilityIdentifier(context.id("shutter"))
        }
        .padding(Tokens.Spacing.l)
        // Clear glass over a bright desk: the edges dim so the controls read (rule 33).
        .background(alignment: .top) { MediaScrim(.top).frame(height: Tokens.Size.hitTarget * 4).ignoresSafeArea(edges: .top) }
        .background(alignment: .bottom) { MediaScrim(.bottom).frame(height: Tokens.Size.hitTarget * 5).ignoresSafeArea(edges: .bottom) }
        .environment(\.colorScheme, .dark)
        .paced(.forge(), value: pages, moves: true)
        .onAppear { pages = context.count("pages") }
        .onChange(of: context.count("pages")) { pages = context.count("pages") }
    }

    /// A sheet of paper with a drawing on it, tilted on the desk, outlined where the edges were found.
    private var page: some View {
        RoundedRectangle(cornerRadius: Tokens.Radius.s)
            .fill(Color(white: 0.96))
            .overlay {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text(context.text("Bracket, rev. B")).font(.headline).foregroundStyle(.black)
                    Image(systemName: "rectangle.and.hand.point.up.left")
                        .font(.largeTitle)
                        .foregroundStyle(.black.opacity(0.7))
                    ForEach(0..<4, id: \.self) { line in
                        Capsule().fill(.black.opacity(0.2)).frame(height: Tokens.Spacing.xxs)
                            .padding(.trailing, CGFloat(line) * Tokens.Spacing.l)
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .aspectRatio(0.72, contentMode: .fit)
            .frame(maxHeight: Tokens.Spacing.xxxl * 6)
            .rotation3DEffect(.degrees(14), axis: (x: 1, y: 0, z: 0.1))
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.Radius.s)
                    .stroke(Color(Tokens.Brand.emberGlow), lineWidth: Tokens.Spacing.xxs + 1)
                    .rotation3DEffect(.degrees(14), axis: (x: 1, y: 0, z: 0.1))
                    .aspectRatio(0.72, contentMode: .fit)
                    .frame(maxHeight: Tokens.Spacing.xxxl * 6)
            }
            .accessibilityElement()
            .accessibilityLabel(Text(context.text("Page found")))
    }

    private var strip: some View {
        HStack(spacing: -Tokens.Spacing.l) {
            ForEach(0..<min(pages, 4), id: \.self) { index in
                RoundedRectangle(cornerRadius: Tokens.Radius.s / 2)
                    .fill(Color(white: 0.96))
                    .frame(width: Tokens.Size.thumbnail * 0.75, height: Tokens.Size.thumbnail)
                    .shadow(radius: Tokens.Spacing.xxs)
                    .rotationEffect(.degrees(Double(index) * 4 - 6))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(context.text("\(pages) pages")))
    }
}

/// After capturing: the model builds on the device, with progress, its steps and a privacy line.
private struct BuildingModelSample: View {
    let context: EntryContext

    private var progress: Double { Double(context.count("coverage")) / 100 }

    private var stage: String {
        switch progress {
        case ..<0.25: "Aligning photos"
        case ..<0.6: "Building the mesh"
        case ..<0.9: "Adding the texture"
        default: "Converting to millimeters"
        }
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            Spacer()
            ProgressView(value: progress)
                .progressViewStyle(.glanceRing(lineWidth: Tokens.Spacing.s))
                .tint(Color(Tokens.Brand.emberGlow))
                .frame(width: Tokens.Spacing.xxxl * 3.5, height: Tokens.Spacing.xxxl * 3.5)
                .overlay {
                    Text(verbatim: progress.formatted(.percent.precision(.fractionLength(0))))
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                }
                .accessibilityElement()
                .accessibilityLabel(Text(context.text("Building the model")))
                .accessibilityValue(Text(progress.formatted(.percent.precision(.fractionLength(0)))))
                .accessibilityIdentifier(context.id("progress"))
            VStack(spacing: Tokens.Spacing.s) {
                Text(context.text(stage)).font(.title3.weight(.semibold))
                Text(context.text("About 4 minutes left · 64 photos")).font(.subheadline).foregroundStyle(.secondary)
            }
            Label(context.text("Built on this iPhone. The photos never leave it.",
                               long: "The model is built on this iPhone, and the photos never leave it unless you share them."),
                  systemImage: "lock.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.vertical, Tokens.Spacing.s)
                .glassEffect(.regular, in: .capsule)
                .accessibilityIdentifier(context.id("privacy"))
            Spacer()
            Button(context.text("Cancel")) {}
                .foregroundStyle(.white)
                .buttonStyle(.glass)
                .controlSize(.large)
                .accessibilityIdentifier(context.id("cancel"))
        }
        .padding(Tokens.Spacing.l)
        .environment(\.colorScheme, .dark)
    }
}
