// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
enum MediaAndCaptureEntries {
    static let all: [GalleryEntry] = [mediaPlaceholders, imageDisplay, zoomPan, quickLook, cameraPlaceholder, scanPlaceholder]

    static let mediaPlaceholders = GalleryEntry(
        id: "native.media-placeholders", name: "Image and video placeholders",
        summary: "Photos and videos while they load, when they fail, and when they're there.",
        group: .mediaAndCapture, layer: .native,
        variants: [Variant("photo", "Photo"), Variant("async-image", "AsyncImage"), Variant("video", "Video poster"),
                   Variant("thumbnails", "Thumbnails")],
        states: [.full, .loading, .error, .empty],
        controls: [.textLength, .choice("ratio", "Aspect", ["4:3", "1:1", "16:9"]),
                   .choice("mode", "Content mode", ["Fill", "Fit"])],
        rules: [1, 22, 23, 33, 42, 43],
        builtFrom: ["AsyncImage(url:transaction:content:)", "AsyncImagePhase", "Image(uiImage:)", ".resizable()",
                    ".scaledToFill()", ".redacted(reason: .placeholder)", ".buttonStyle(.glass)", ".background(_:in: .capsule)",
                    "LazyVGrid"],
        usedIn: ["Discover", "Model page", "Projects", "Live printer"],
        whenToUse: "Any picture or video in content: model renders, Discover photos, timelapses, the printer camera. Keep the frame's size while it loads, say plainly when it fails and offer Retry, and when there's no picture yet show the model's own symbol with one tinted Add Photo. Controls over the media are glass; the caption card below is solid.",
        whenNotToUse: "Not a spinner on its own in an empty area: keep the layout. Don't put glass on the photo itself, or caption text on glass over it.",
        motion: "The image fades in where the placeholder was; the play button's symbol swaps with a replace effect. With Reduce Motion the image appears at once.",
        snippet: """
        AsyncImage(url: model.photoURL) { phase in
            switch phase {
            case .success(let image): image.resizable().scaledToFill()
            case .failure: PhotoError(retry: reload)
            default: Color.secondary.opacity(0.2).overlay { ProgressView() }
            }
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 14))
        """,
        backdrop: .grouped
    ) { context in
        MediaPlaceholdersStage(context: context)
    }

    static let cameraPlaceholder = GalleryEntry(
        id: "native.camera-placeholder", name: "Camera placeholder",
        summary: "Capture's full-bleed view: the feed, a shutter, modes and a hint.",
        group: .mediaAndCapture, layer: .native,
        variants: [Variant("photo", "Photo"), Variant("scan", "Scan"), Variant("permission", "Before asking")],
        states: [.full, .loading, .error, .empty],
        controls: [.textLength, .toggle("hint", "Instruction", true),
                   .count("shots", "Photos taken", 0...40, initial: 14)],
        rules: [1, 7, 22, 24, 26, 33, 43],
        builtFrom: [".buttonStyle(.glass)", ".buttonBorderShape(.circle)", ".glassEffect(.clear.interactive(), in: .circle)",
                    "GlassEffectContainer", "Button(role: .close)", ".background(_:in: .capsule)",
                    ".sensoryFeedback(_:trigger:)", "ContentUnavailableView",
                    ".stickyBar(.bottom) (ForgeUI, on .safeAreaBar)", ".buttonStyle(.borderedProminent)", ".tint(.accentFill)"],
        usedIn: ["Capture", "Scan", "Measure"],
        whenToUse: "Capture screens: the camera fills the screen and every control floats over it in glass, with one short instruction on a dark capsule that reads over any picture. The shutter is the one big target; modes sit in a strip above it.",
        whenNotToUse: "Not for showing a finished photo or the printer's camera, which are content. Never ask for the camera before the person reaches this screen and knows why: Before Asking says what it's for and what stays on the device, then iOS asks (rule 26). When it's off, say so with the same privacy line and a way to Settings; with no camera at all, offer import instead.",
        motion: "The shutter dips under the finger with a light tap; the mode strip's selection slides; in Scan the dial fills as photos are taken. With Reduce Motion the dial and selection change at once.",
        snippet: """
        ZStack {
            feed.ignoresSafeArea()
            VStack {
                Text("Walk slowly around the object")
                    .padding()
                    .foregroundStyle(.white)
                    .background(.black.opacity(0.7), in: .capsule)
                Spacer()
                Button { capture() } label: {
                    Circle().fill(.white).padding(8)
                        .frame(width: 77, height: 77)
                }
                .buttonStyle(.plain)
                .glassEffect(.clear.interactive(), in: .circle)
            }
        }
        """,
        stage: .screen, backdrop: .darkPhoto
    ) { context in
        CameraPlaceholderStage(context: context)
    }
}

// MARK: - Image and video placeholders

private struct MediaPlaceholdersStage: View {
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if context.state == .empty {
                MediaFrame(context: context) { MediaEmpty(context: context) }
            } else {
                switch context.variant {
                case "async-image": AsyncPhotoSample(context: context)
                case "video": VideoPosterSample(context: context)
                case "thumbnails": ThumbnailGridSample(context: context)
                default: PhotoSample(context: context)
                }
            }
            MediaCaption(context: context)
        }
        .inCard(padding: 0)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .frame(maxWidth: Tokens.Spacing.xxxl * 8)
    }
}

private extension EntryContext {
    var mediaRatio: CGFloat {
        switch choice("ratio") {
        case "1:1": 1
        case "16:9": 16 / 9
        default: 4 / 3
        }
    }

    var mediaFills: Bool { choice("mode") != "Fit" }
}

/// The solid caption under the media: content, so no glass (rule 33).
private struct MediaCaption: View {
    let context: EntryContext
    private var model: Samples.Model { Samples.models[0] }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(context.text(context.variant == "video" ? "Timelapse: \(model.name)" : model.name,
                              long: context.variant == "video" ? "Timelapse: \(model.name) on the Ender 3 Pro" : "\(model.name), the classic test boat"))
                .font(.headline)
            Text(context.text(context.variant == "thumbnails" ? "6 photos · \(model.license)" : "\(model.author) · \(model.license)"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .redacted(reason: context.state == .loading ? .placeholder : [])
    }
}

/// The frame every sample shares: the aspect the control asks for, filled or fitted.
private struct MediaFrame<Content: View>: View {
    let context: EntryContext
    @ViewBuilder let content: Content

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .aspectRatio(context.mediaRatio, contentMode: .fit)
            .overlay { content }
            .clipped()
    }
}

/// The error the samples share: what happened, and Retry (rule 22).
private struct MediaError: View {
    let context: EntryContext
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.title)
                .foregroundStyle(.secondary)
            Text(context.text(message))
                .font(.subheadline)
                .multilineTextAlignment(.center)
            Button(context.text("Retry"), systemImage: "arrow.clockwise", action: retry)
                .buttonStyle(.bordered)
                .accessibilityIdentifier(context.id("retry"))
        }
        .padding(Tokens.Spacing.l)
    }
}

/// No picture yet: the model's own symbol keeps the frame, with the one action that fills it
/// (rule 22), tinted as an empty state's action (rule 23).
private struct MediaEmpty: View {
    let context: EntryContext
    private var model: Samples.Model { Samples.models[0] }

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            IconTile(systemImage: model.systemImage, color: model.color)
            Text(context.text("No photo yet", long: "There's no photo of this model yet"))
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
            Button(context.text("Add Photo"), systemImage: "camera") {}
                .buttonStyle(.bordered)
                .accessibilityIdentifier(context.id("add-photo"))
        }
        .padding(Tokens.Spacing.l)
    }
}

/// A project's photos as a grid of thumbnails, each in its own phase: loaded, still loading,
/// failed, a video with its length, and one with no photo.
private struct ThumbnailGridSample: View {
    let context: EntryContext
    @State private var photo: UIImage?
    @State private var night: UIImage?
    @State private var retried = false

    private enum Tile: String, CaseIterable, Identifiable {
        case photo, night, loading, failed, video, none
        var id: String { rawValue }
    }

    var body: some View {
        Group {
            if context.state == .error {
                MediaFrame(context: context) {
                    MediaError(context: context, message: "Couldn't load the photos.") { retried.toggle() }
                }
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.xs), count: 3),
                          spacing: Tokens.Spacing.xs) {
                    ForEach(Tile.allCases) { tile in
                        Rectangle()
                            .fill(.quaternary)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { content(context.state == .loading ? .loading : tile) }
                            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                            .accessibilityIdentifier(context.id("thumbnail-\(tile.rawValue)"))
                    }
                }
                .padding(Tokens.Spacing.xs)
            }
        }
        .onAppear {
            photo = GlassSamplePhoto.image(.photo)
            night = GlassSamplePhoto.image(.darkPhoto)
        }
    }

    @ViewBuilder private func content(_ tile: Tile) -> some View {
        switch tile {
        case .photo:
            if let photo { Image(uiImage: photo).resizable().scaledToFill().accessibilityLabel(Text(context.text("Benchy on the plate"))) }
        case .night:
            if let night { Image(uiImage: night).resizable().scaledToFill().accessibilityLabel(Text(context.text("Benchy at night"))) }
        case .loading:
            ProgressView()
        case .failed:
            Button(context.text("Retry"), systemImage: retried ? "arrow.clockwise" : "photo.badge.exclamationmark") {
                retried.toggle()
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(.secondary)
            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(Text(context.text("Couldn't load. Retry")))
        case .video:
            if let night {
                Image(uiImage: night).resizable().scaledToFill()
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.title3)
                            .foregroundStyle(.white)
                            .shadow(radius: Tokens.Spacing.xs)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Text(verbatim: Duration.seconds(42).formatted(.time(pattern: .minuteSecond)))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .shadow(radius: Tokens.Spacing.xs)
                            .padding(Tokens.Spacing.xs)
                    }
                    .accessibilityElement()
                    .accessibilityLabel(Text(context.text("Timelapse, 42 seconds")))
            }
        case .none:
            Image(systemName: Samples.models[0].systemImage)
                .font(.title2)
                .foregroundStyle(.tertiary)
                .accessibilityLabel(Text(context.text("No photo")))
        }
    }
}

/// A photo: the drawn landscape rendered to a real `UIImage`, shown with `Image`.
private struct PhotoSample: View {
    let context: EntryContext
    @State private var photo: UIImage?
    @State private var saved = false
    @State private var attempt = 0

    var body: some View {
        MediaFrame(context: context) {
            switch context.state {
            case .loading:
                ProgressView()
            case .error:
                MediaError(context: context, message: "Couldn't load the photo.") { attempt += 1 }
            default:
                if let photo {
                    if context.mediaFills {
                        Image(uiImage: photo).resizable().scaledToFill()
                    } else {
                        Image(uiImage: photo).resizable().scaledToFit()
                    }
                } else {
                    ProgressView()
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if context.state == .full {
                Button(context.text(saved ? "Saved" : "Save"), systemImage: saved ? "bookmark.fill" : "bookmark") {
                    saved.toggle()
                }
                .labelStyle(.iconOnly)
                .contentTransition(.symbolEffect(.replace))
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .padding(Tokens.Spacing.s)
                .accessibilityIdentifier(context.id("save"))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(context.text("Photo of Benchy")))
        .accessibilityIdentifier(context.id("photo"))
        .onAppear { photo = GlassSamplePhoto.image(.photo) }
    }
}

/// `AsyncImage` through its phases with no network: a written file for success, no URL for
/// loading, a file that doesn't exist for failure.
private struct AsyncPhotoSample: View {
    let context: EntryContext
    @State private var url: URL?
    @State private var attempt = 0
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot

    var body: some View {
        MediaFrame(context: context) {
            // Under the tests the loaded and failed phases are drawn directly: AsyncImage loads
            // on its own schedule, so a snapshot would catch it before or after.
            if isSnapshot, context.state == .full, let photo = GlassSamplePhoto.image(.photo) {
                if context.mediaFills {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else {
                    Image(uiImage: photo).resizable().scaledToFit()
                }
            } else if isSnapshot, context.state == .error {
                failure
            } else {
                asyncImage
            }
        }
        .accessibilityIdentifier(context.id("async-image"))
        .task(id: context.state) {
            switch context.state {
            case .full: url = GlassSamplePhoto.fileURL(.photo)
            case .error: url = GlassSamplePhoto.missingURL
            default: url = nil
            }
        }
    }

    private var asyncImage: some View {
        AsyncImage(url: url, transaction: Transaction(animation: motion.resolve(.forge()))) { phase in
            switch phase {
            case .success(let image):
                if context.mediaFills {
                    image.resizable().scaledToFill()
                } else {
                    image.resizable().scaledToFit()
                }
            case .failure:
                failure
            case .empty:
                ProgressView()
            @unknown default:
                ProgressView()
            }
        }
        .id(attempt)
    }

    private var failure: some View {
        MediaError(context: context, message: "Couldn't load the photo. Check the connection and try again.") {
            attempt += 1
        }
    }
}

/// A video's poster frame with a glass play button and its length; the player itself isn't
/// needed to judge the layout.
private struct VideoPosterSample: View {
    let context: EntryContext
    @State private var poster: UIImage?
    @State private var playing = false
    @State private var attempt = 0

    var body: some View {
        MediaFrame(context: context) {
            switch context.state {
            case .loading:
                ProgressView()
            case .error:
                MediaError(context: context, message: "Couldn't load the video.") { attempt += 1 }
            default:
                if let poster {
                    Group {
                        if context.mediaFills {
                            Image(uiImage: poster).resizable().scaledToFill()
                        } else {
                            Image(uiImage: poster).resizable().scaledToFit()
                        }
                    }
                    .overlay {
                        Button(context.text(playing ? "Pause" : "Play"), systemImage: playing ? "pause.fill" : "play.fill") {
                            playing.toggle()
                        }
                        .labelStyle(.iconOnly)
                        .font(.title)
                        .contentTransition(.symbolEffect(.replace))
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.extraLarge)
                        .accessibilityIdentifier(context.id("play"))
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Text(verbatim: Duration.seconds(42).formatted(.time(pattern: .minuteSecond)))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .padding(.horizontal, Tokens.Spacing.s)
                            .padding(.vertical, Tokens.Spacing.xxs)
                            .mediaScrim()
                            .padding(Tokens.Spacing.s)
                            .accessibilityLabel(Text(context.text("42 seconds")))
                    }
                } else {
                    ProgressView()
                }
            }
        }
        .accessibilityIdentifier(context.id("video"))
        .onAppear { poster = GlassSamplePhoto.image(.darkPhoto) }
    }
}

// MARK: - Camera placeholder

private struct CameraPlaceholderStage: View {
    let context: EntryContext

    var body: some View {
        ZStack {
            Backdrop(.darkPhoto)
                .ignoresSafeArea()
                .blur(radius: context.state == .loading ? Tokens.Spacing.l : 0)
            switch context.state {
            case .loading:
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                    .environment(\.colorScheme, .dark)
            case .error:
                ContentUnavailableView {
                    Label(context.text("Camera is off"), systemImage: "video.slash.fill")
                } description: {
                    Text(context.text("Thingforge uses the camera only to photograph what you scan. The photos stay on this iPhone.",
                                      long: "Thingforge uses the camera only to photograph the object you scan, and the photos stay on this iPhone unless you share them."))
                } actions: {
                    Button(context.text("Open Settings")) {}
                        .buttonStyle(.glassProminent).tint(.accentFill)
                        .accessibilityIdentifier(context.id("settings"))
                }
                .environment(\.colorScheme, .dark)
            case .empty:
                ContentUnavailableView {
                    Label(context.text("No camera to scan with"), systemImage: "camera.badge.ellipsis")
                } description: {
                    Text(context.text("This device has no camera that can scan. Import photos or a model instead.",
                                      long: "This device has no camera that can scan objects. Import photos you've taken, or a finished model, instead."))
                } actions: {
                    Button(context.text("Import from Files"), systemImage: "folder") {}
                        .foregroundStyle(.white)
                        .buttonStyle(.glass)
                        .accessibilityIdentifier(context.id("import"))
                }
                .environment(\.colorScheme, .dark)
            default:
                if context.variant == "permission" {
                    CameraPermissionPrimer(context: context)
                } else {
                    CameraControls(context: context)
                }
            }
        }
    }
}

/// Before iOS asks: what the camera is for and what stays on the device (rule 26), with the
/// buttons stacked at the bottom (rule 24). Continue is what shows iOS's own prompt.
private struct CameraPermissionPrimer: View {
    let context: EntryContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                Image(systemName: "camera.viewfinder")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                Text(context.text("Scan with the camera", long: "Scan a real object with the camera"))
                    .font(.title.bold())
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    point("cube.transparent", context.text("Walk around an object and Thingforge turns the photos into a model you can print."))
                    point("ruler", context.text("Measure a part to model a replacement."))
                    point("lock.fill", context.text("The photos and the model stay on this iPhone. Nothing is uploaded.",
                                                    long: "The photos and the model are made and kept on this iPhone. Nothing is uploaded unless you share it."))
                        .accessibilityIdentifier(context.id("privacy"))
                }
            }
            .padding(Tokens.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .stickyBar(.bottom) {
            VStack(spacing: Tokens.Spacing.s) {
                Button {} label: {
                    Text(context.text("Continue")).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(.accentFill)
                .controlSize(.large)
                .accessibilityIdentifier(context.id("continue"))
                Button(context.text("Not Now")) {}
                    .controlSize(.large)
                    .accessibilityIdentifier(context.id("not-now"))
            }
            .padding(Tokens.Spacing.l)
        }
        .background(.background)
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(.body)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
        }
    }
}

private enum CaptureMode: String, CaseIterable, Identifiable {
    case photo = "Photo", scan = "Scan", measure = "Measure"
    var id: String { rawValue }
}

/// The capture controls over the feed. The camera is always dark, so they read in Dark.
private struct CameraControls: View {
    let context: EntryContext
    @State private var mode: CaptureMode = .photo
    @State private var flash = false
    @State private var shots = 0
    @State private var lastPhoto: UIImage?
    @Namespace private var modeSelection

    private var scanning: Bool { mode == .scan }
    private let target = 40

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            topBar
            if context.flag("hint") {
                Text(context.text(scanning ? "Walk slowly around the object" : "Fill the frame with the model",
                                  long: scanning ? "Walk slowly around the object and keep it in the middle of the frame"
                                                 : "Fill the frame with the model, in soft, even light"))
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.s)
                    .mediaScrim()
                    .padding(.horizontal, Tokens.Spacing.l)
                    .accessibilityIdentifier(context.id("hint"))
            }
            Spacer(minLength: Tokens.Spacing.l)
            if scanning {
                CaptureReticle(progress: Double(shots) / Double(target))
                    .padding(.horizontal, Tokens.Spacing.xxxl)
                    .accessibilityElement()
                    .accessibilityLabel(Text(context.text("\(shots) of \(target) photos")))
            }
            Spacer(minLength: Tokens.Spacing.l)
            modeStrip
            bottomBar
        }
        .padding(Tokens.Spacing.l)
        .environment(\.colorScheme, .dark)
        .paced(.forge(), value: mode, moves: true)
        .paced(.forge(), value: shots)
        .sensoryFeedback(.impact(weight: .light), trigger: shots)
        .onAppear { sync() }
        .onChange(of: "\(context.variant) \(context.count("shots"))") { sync() }
    }

    private func sync() {
        mode = context.variant == "scan" ? .scan : .photo
        shots = context.count("shots")
        lastPhoto = GlassSamplePhoto.image(.photo)
    }

    private var topBar: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            HStack {
                Button(role: .close) {}
                    .accessibilityIdentifier(context.id("close"))
                Spacer()
                Button(context.text(flash ? "Flash on" : "Flash off"), systemImage: flash ? "bolt.fill" : "bolt.slash.fill") {
                    flash.toggle()
                }
                .foregroundStyle(flash ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityIdentifier(context.id("flash"))
                Button(context.text("Grid"), systemImage: "grid") {}
                    .accessibilityIdentifier(context.id("grid"))
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(.white)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
        }
    }

    private var modeStrip: some View {
        HStack(spacing: Tokens.Spacing.xxs) {
            ForEach(CaptureMode.allCases) { item in
                Button {
                    mode = item
                } label: {
                    Text(context.text(item.rawValue))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(item == mode ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .padding(.horizontal, Tokens.Spacing.m)
                        .frame(minHeight: Tokens.Size.hitTarget)
                        .background {
                            if item == mode {
                                Capsule()
                                    .fill(.white.opacity(0.18))
                                    .matchedGeometryEffect(id: "mode", in: modeSelection)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == mode ? .isSelected : [])
                .accessibilityIdentifier(context.id("mode-\(item.rawValue.lowercased())"))
            }
        }
        .padding(Tokens.Spacing.xxs)
        .glassEffect(.clear, in: .capsule)
    }

    private var bottomBar: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            HStack {
                Image(uiImage: lastPhoto ?? UIImage())
                    .resizable()
                    .scaledToFill()
                    .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                    .overlay { RoundedRectangle(cornerRadius: Tokens.Radius.m).strokeBorder(.white.opacity(0.6)) }
                    .accessibilityLabel(Text(context.text("Last photo")))
                Spacer()
                Button {
                    if scanning { shots = shots >= target ? 0 : shots + 1 } else { shots += 1 }
                } label: {
                    Circle()
                        .fill(.white)
                        .padding(Tokens.Spacing.s)
                        .frame(width: Tokens.Size.hitTarget * 1.75, height: Tokens.Size.hitTarget * 1.75)
                }
                .buttonStyle(.plain)
                .glassEffect(.clear.interactive(), in: .circle)
                .accessibilityLabel(Text(context.text(scanning ? "Take photo \(shots + 1)" : "Take photo")))
                .accessibilityIdentifier(context.id("shutter"))
                Spacer()
                Button(context.text("Switch camera"), systemImage: "arrow.triangle.2.circlepath") {}
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .accessibilityIdentifier(context.id("switch"))
            }
        }
    }
}

/// Corner brackets around the object and a dial of ticks that fills as photos are taken: the
/// camera's own art, drawn over the feed.
private struct CaptureReticle: View {
    let progress: Double
    private let ticks = 60

    var body: some View {
        ZStack {
            ForEach(0..<ticks, id: \.self) { index in
                Capsule()
                    .fill(Double(index) / Double(ticks) < progress ? Color(Tokens.Brand.emberGlow) : .white.opacity(0.35))
                    .frame(width: Tokens.Spacing.xxs, height: Tokens.Spacing.m)
                    .offset(y: -Tokens.Spacing.xxxl * 2.4)
                    .rotationEffect(.degrees(Double(index) / Double(ticks) * 360))
            }
            ReticleCorners()
                .stroke(.white, style: StrokeStyle(lineWidth: Tokens.Spacing.xxs + 1, lineCap: .round))
                .padding(Tokens.Spacing.xxxl * 1.2)
        }
        .frame(width: Tokens.Spacing.xxxl * 5.2, height: Tokens.Spacing.xxxl * 5.2)
    }
}

private struct ReticleCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm = min(rect.width, rect.height) * 0.22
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
