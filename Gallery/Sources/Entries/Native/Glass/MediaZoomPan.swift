// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension MediaAndCaptureEntries {
    static let zoomPan = GalleryEntry(
        id: "native.zoom-pan", name: "Zoom and pan",
        summary: "Pinch to zoom, drag to pan, double-tap to reset, with buttons that do the same.",
        group: .mediaAndCapture, layer: .native,
        variants: [Variant("photo", "Photo"), Variant("scroll", "In a scroll view"), Variant("camera", "Printer camera")],
        states: [.full, .loading, .error],
        controls: [.choice("max", "Most zoom", ["2×", "4×", "8×"], initial: "4×"), .toggle("buttons", "Zoom buttons", true),
                   .textLength],
        rules: [1, 22, 33, 39, 42, 43],
        builtFrom: ["MagnifyGesture", "DragGesture", ".simultaneously(with:)", ".onTapGesture(count: 2)", "@GestureState",
                    ".scaleEffect(_:)", ".accessibilityZoomAction(_:)", "ScrollView([.horizontal, .vertical])",
                    ".buttonStyle(.glass)", ".background(_:in: .capsule)"],
        usedIn: ["Photo viewer", "Live printer camera", "Scan review"],
        whenToUse: "A photo or camera view someone needs to inspect: a failed first layer, a stringing close-up, the live camera. Pinch zooms about the fingers, drag pans only when zoomed, double-tap goes back to the whole picture. Glass buttons do the same for people who can't pinch, and VoiceOver's zoom action works too (rule 43).",
        whenNotToUse: "The 3D plate or the G-code view: they have their own camera. Content in a scrolling page, where a pinch would fight the scroll: open the photo full screen first. iOS has no native zoom for a SwiftUI ScrollView, so In a Scroll View grows the content and lets the scroll view pan it.",
        motion: "The picture follows the fingers directly; letting go past the edge settles it back with a spring, and double-tap eases back to 1×. With Reduce Motion it lands at once.",
        snippet: """
        image
            .scaleEffect(scale * pinch)
            .offset(offset + drag)
            .gesture(MagnifyGesture().updating($pinch) { value, pinch, _ in
                pinch = value.magnification
            }.simultaneously(with: DragGesture().updating($drag) { value, drag, _ in
                drag = value.translation
            }))
            .onTapGesture(count: 2) { reset() }
            .accessibilityZoomAction { zoom($0.direction) }
        """,
        stage: .inline(minHeight: 380), backdrop: .grouped
    ) { context in
        ZoomPanStage(context: context)
    }
}

private extension EntryContext {
    var maxZoom: CGFloat {
        switch choice("max") {
        case "2×": 2
        case "8×": 8
        default: 4
        }
    }
}

private struct ZoomPanStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.state {
            case .loading:
                frame { ProgressView().controlSize(.large) }
            case .error:
                frame {
                    VStack(spacing: Tokens.Spacing.s) {
                        Image(systemName: "video.slash.fill").font(.title).foregroundStyle(.secondary)
                        Text(context.text("The camera stopped sending pictures.", long: "The Ender 3 Pro's camera stopped sending pictures. It may be off, or the printer lost Wi-Fi."))
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                        Button(context.text("Retry"), systemImage: "arrow.clockwise") {}
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier(context.id("retry"))
                    }
                    .padding(Tokens.Spacing.l)
                }
            default:
                switch context.variant {
                case "scroll": ScrollZoomSample(context: context)
                default: GestureZoomSample(context: context)
                }
            }
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 9)
    }

    private func frame(@ViewBuilder content: () -> some View) -> some View {
        Rectangle()
            .fill(.quaternary)
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay { content() }
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
    }
}

/// Pinch and drag on the picture, clamped so it never leaves the frame.
private struct GestureZoomSample: View {
    let context: EntryContext
    @State private var photo: UIImage?
    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var size: CGSize = .zero
    @State private var rotation = 0
    @State private var flipped = false
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGalleryThumbnail) private var isThumbnail

    private var isCamera: Bool { context.variant == "camera" }
    private var liveScale: CGFloat { min(context.maxZoom * 1.2, max(0.8, scale * pinch)) }

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            picture
            if context.flag("buttons") && !isThumbnail { buttons }
        }
        .onAppear { photo = GlassSamplePhoto.image(isCamera ? .darkPhoto : .photo) }
        .onChange(of: context.variant) {
            photo = GlassSamplePhoto.image(isCamera ? .darkPhoto : .photo)
            reset()
        }
        .onChange(of: context.maxZoom) { set(scale: min(scale, context.maxZoom)) }
    }

    private var picture: some View {
        Rectangle()
            .fill(.black)
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .rotationEffect(.degrees(Double(rotation)))
                        .scaleEffect(x: flipped ? -1 : 1, y: 1)
                        .scaleEffect(liveScale)
                        .offset(x: offset.width + drag.width, y: offset.height + drag.height)
                }
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .overlay(alignment: .topLeading) { badges }
            .contentShape(.rect)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .gesture(magnify.simultaneously(with: pan))
            .onTapGesture(count: 2) { reset() }
            .accessibilityElement()
            .accessibilityLabel(Text(context.text(isCamera ? "Ender 3 Pro camera" : "Benchy on the plate")))
            .accessibilityValue(Text(zoomText))
            .accessibilityHint(Text(context.text("Double-tap with three fingers to zoom")))
            .accessibilityZoomAction { action in
                set(scale: action.direction == .zoomIn ? scale * 2 : scale / 2)
            }
            .accessibilityIdentifier(context.id("picture"))
    }

    private var zoomText: String {
        "\(Double(scale).formatted(.number.precision(.fractionLength(0...1))))×"
    }

    /// The zoom level on a dark scrim, and on the camera a solid Live capsule: words over the
    /// picture, not glass (rule 33).
    private var badges: some View {
        HStack(spacing: Tokens.Spacing.s) {
            if isCamera {
                Label(context.text("Live"), systemImage: "dot.radiowaves.left.and.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xxs)
                    .background(Color(Tokens.Color.Printer.error), in: .capsule)
            }
            Text(verbatim: zoomText)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(scale)))
                .padding(.horizontal, Tokens.Spacing.s)
                .padding(.vertical, Tokens.Spacing.xxs)
                .mediaScrim()
                .accessibilityHidden(true)
        }
        .padding(Tokens.Spacing.s)
    }

    private var buttons: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            HStack(spacing: Tokens.Spacing.m) {
                Button(context.text("Zoom out"), systemImage: "minus.magnifyingglass") { set(scale: scale / 2) }
                    .disabled(scale <= 1)
                    .accessibilityIdentifier(context.id("zoom-out"))
                Button(context.text("Zoom in"), systemImage: "plus.magnifyingglass") { set(scale: scale * 2) }
                    .disabled(scale >= context.maxZoom)
                    .accessibilityIdentifier(context.id("zoom-in"))
                Button(context.text("Fit"), systemImage: "arrow.down.right.and.arrow.up.left") { reset() }
                    .disabled(scale == 1 && offset == .zero)
                    .accessibilityIdentifier(context.id("reset"))
                if isCamera {
                    Button(context.text("Rotate"), systemImage: "rotate.right") { rotation = (rotation + 90) % 360 }
                        .accessibilityIdentifier(context.id("rotate"))
                    Button(context.text("Flip"), systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") {
                        flipped.toggle()
                    }
                    .accessibilityIdentifier(context.id("flip"))
                }
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
        }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .updating($pinch) { value, pinch, _ in pinch = value.magnification }
            .onEnded { value in set(scale: scale * value.magnification) }
    }

    private var pan: some Gesture {
        DragGesture()
            .updating($drag) { value, drag, _ in
                if scale > 1 { drag = value.translation }
            }
            .onEnded { value in
                guard scale > 1 else { return }
                withAnimation(motion.resolveMovement(.forge())) {
                    offset = clamped(CGSize(width: offset.width + value.translation.width,
                                            height: offset.height + value.translation.height), scale: scale)
                }
            }
    }

    private func set(scale newScale: CGFloat) {
        withAnimation(motion.resolveMovement(.forge())) {
            scale = min(context.maxZoom, max(1, newScale))
            offset = clamped(offset, scale: scale)
        }
    }

    private func reset() {
        withAnimation(motion.resolveMovement(.forge())) {
            scale = 1
            offset = .zero
        }
    }

    /// Keeps the zoomed picture covering the frame: it can pan as far as it overhangs.
    private func clamped(_ proposed: CGSize, scale: CGFloat) -> CGSize {
        let limitX = size.width * (scale - 1) / 2
        let limitY = size.height * (scale - 1) / 2
        return CGSize(width: min(limitX, max(-limitX, proposed.width)), height: min(limitY, max(-limitY, proposed.height)))
    }
}

/// A two-way scroll view over content that grows with the zoom: the scroll view pans it and
/// keeps the scroll indicators, the buttons and a pinch set the size.
private struct ScrollZoomSample: View {
    let context: EntryContext
    @State private var photo: UIImage?
    @State private var scale: CGFloat = 2
    @State private var width: CGFloat = 0
    @GestureState private var pinch: CGFloat = 1
    @Environment(\.forgeMotion) private var motion

    private var liveScale: CGFloat { min(context.maxZoom, max(1, scale * pinch)) }

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            ScrollView([.horizontal, .vertical]) {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width * liveScale, height: width * 3 / 4 * liveScale)
                }
            }
            .defaultScrollAnchor(.center)
            .aspectRatio(4 / 3, contentMode: .fit)
            .background(.black)
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .simultaneousGesture(MagnifyGesture()
                .updating($pinch) { value, pinch, _ in pinch = value.magnification }
                .onEnded { value in set(scale * value.magnification) })
            .onTapGesture(count: 2) { set(1) }
            .accessibilityZoomAction { action in set(action.direction == .zoomIn ? scale * 2 : scale / 2) }
            .accessibilityLabel(Text(context.text("Benchy on the plate")))
            .accessibilityValue(Text(verbatim: "\(Double(scale).formatted(.number.precision(.fractionLength(0...1))))×"))
            .accessibilityIdentifier(context.id("scroll"))

            if context.flag("buttons") {
                HStack(spacing: Tokens.Spacing.m) {
                    Button(context.text("Zoom out"), systemImage: "minus.magnifyingglass") { set(scale / 2) }
                        .disabled(scale <= 1)
                        .accessibilityIdentifier(context.id("zoom-out"))
                    Text(verbatim: "\(Double(scale).formatted(.number.precision(.fractionLength(0...1))))×")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .frame(minWidth: Tokens.Size.hitTarget)
                        .accessibilityHidden(true)
                    Button(context.text("Zoom in"), systemImage: "plus.magnifyingglass") { set(scale * 2) }
                        .disabled(scale >= context.maxZoom)
                        .accessibilityIdentifier(context.id("zoom-in"))
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
            }
        }
        .onAppear { photo = GlassSamplePhoto.image(.photo) }
    }

    private func set(_ newScale: CGFloat) {
        withAnimation(motion.resolveMovement(.forge())) { scale = min(context.maxZoom, max(1, newScale)) }
    }
}
