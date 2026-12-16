// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The stage: the live entry at real size over its backdrop, interactive. Compare splits it
/// into System beside Thingforge, or Light beside Dark; Replay draws it again, so it appears
/// the way it does in the app. A whole-screen entry shows as a picture of itself, and the
/// whole stage runs it live, at full height (Try It).
struct StageView: View {
    let entry: GalleryEntry
    let context: EntryContext
    let sizing: StageSizing
    let backdrop: BackdropKind
    let compare: EntryPage.Compare
    let replay: Int
    let capture: StageCapture
    /// Where Try It grows from.
    let zoom: Namespace.ID
    /// Opens the entry live, at full height: whole-screen entries run there.
    let openFullScreen: () -> Void
    @Environment(GallerySettings.self) private var settings: GallerySettings?
    private var complexion: Complexion { settings?.complexion ?? .ember }
    @Environment(TryItPreference.self) private var tryIt: TryItPreference?

    @Environment(\.stageWidth) private var stageWidth
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            switch compare {
            case .off:
                stage(isZoomSource: true)
            case .theme:
                split(stage(isZoomSource: true).galleryLook(GalleryLook(theme: .system, complexion: complexion)), Text("System"),
                      stage(presents: false)
                          .galleryLook(GalleryLook(theme: .thingforge, complexion: complexion)), Text("Thingforge"))
            case .appearance:
                split(stage(scheme: .light, isZoomSource: true).environment(\.colorScheme, .light), Text("Light"),
                      stage(scheme: .dark, presents: false).environment(\.colorScheme, .dark), Text("Dark"))
            }
        }
        .frame(maxWidth: stageWidth.width ?? .infinity)
        .frame(maxWidth: .infinity)
        .environment(\.horizontalSizeClass, narrowed ? .compact : sizeClass)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { capture.frame = $0 }
        .task(id: CaptureKey(variant: context.variant, state: context.state, values: context.values, compare: compare,
                             backdrop: backdrop, replay: replay, sizing: sizing)) {
            try? await Task.sleep(for: .milliseconds(700))
            capture.take()
        }
    }

    /// The stage is narrowed below the medium breakpoint, so the entry lays out as on a phone.
    private var narrowed: Bool {
        guard let width = stageWidth.width else { return false }
        return width < WorkspaceLayout.mediumMinWidth
    }

    /// A filling entry's stage runs to the window's edges in a compact window, like a settings
    /// page; everywhere else the stage is a rounded card.
    static func isEdgeToEdge(_ stage: StageKind, in sizeClass: UserInterfaceSizeClass?) -> Bool {
        stage.isFill && sizeClass != .regular
    }

    private func stage(scheme: ColorScheme? = nil, presents: Bool = true,
                       isZoomSource: Bool = false) -> some View {
        ZStack {
            Backdrop(backdrop)
            if entry.stage.isScreen {
                screen(scheme: scheme, presents: presents)
            } else {
                entry.view(context)
                    .stageSizing(sizing, on: entry.stage)
                    .environment(\.presentsOnAppear, presents)
                    .id(replay)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .frame(minHeight: minHeight, maxHeight: entry.stage.isScreen ? screenHeight : nil)
        .clipShape(.rect(cornerRadius: Self.isEdgeToEdge(entry.stage, in: sizeClass) ? 0 : Tokens.Radius.xl))
        .zoomSource(id: isZoomSource ? entry.id : "\(entry.id).compared", in: zoom)
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: replay)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(GalleryID.stage(entry.id))
    }

    /// A whole-screen entry: its picture, and the whole stage a button that runs it live. Try It
    /// sits on the picture as a large glass button, or the corner button in the stage's corner.
    private func screen(scheme: ColorScheme?, presents: Bool) -> some View {
        let corner = tryIt?.style == .cornerButton
        return Button(action: openFullScreen) {
            ScreenPicture(entry: entry, context: context, presents: presents, colorScheme: scheme,
                          size: screenSize)
                .id(replay)
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .overlay(alignment: corner ? .topTrailing : .center) {
                    if corner { cornerButton } else { tryItButton }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Try It"))
        .accessibilityHint(Text("Runs \(Text(entry.name)) live."))
        .accessibilityIdentifier(context.id("try-it"))
    }

    private var tryItButton: some View {
        Label("Try It", systemImage: "play.fill")
            .font(.title3.weight(.semibold))
            .padding(.horizontal, Tokens.Spacing.xl)
            .padding(.vertical, Tokens.Spacing.m)
            .glassEffect(.regular.interactive(), in: .capsule)
    }

    private var cornerButton: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.body.weight(.semibold))
            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
            .glassEffect(.regular.interactive(), in: .circle)
            .padding(Tokens.Spacing.s)
    }

    /// The window a whole-screen entry is drawn in: the variant's platform's, if it has one, or
    /// else a phone's, or a regular-width one on iPad.
    private var screenSize: CGSize {
        let platform = entry.variant(context.variant).onlyPlatform
            ?? (sizeClass == .regular && compare == .off ? .iPad : .iPhone)
        return platform == .iPad ? CGSize(width: 1024, height: 768) : CGSize(width: 393, height: 852)
    }

    private func split(_ first: some View, _ firstLabel: Text, _ second: some View, _ secondLabel: Text) -> some View {
        let layout = sizeClass == .regular && !entry.stage.isScreen
            ? AnyLayout(HStackLayout(spacing: Tokens.Spacing.m)) : AnyLayout(VStackLayout(spacing: Tokens.Spacing.m))
        return layout {
            VStack(spacing: Tokens.Spacing.xs) { first; firstLabel.font(.caption).foregroundStyle(.secondary) }
            VStack(spacing: Tokens.Spacing.xs) { second; secondLabel.font(.caption).foregroundStyle(.secondary) }
        }
    }

    private var minHeight: CGFloat { entry.stage.minHeight ?? screenHeight }

    /// A phone's proportions for a whole-screen entry, no taller than the window allows; a
    /// landscape iPad picture in a phone's stage keeps to its own proportions.
    private var screenHeight: CGFloat {
        if sizeClass == .regular { return 720 }
        return screenSize.width > screenSize.height ? 320 : 620
    }
}

private struct CaptureKey: Equatable {
    let variant: String
    let state: EntryState
    let values: ControlValues
    let compare: EntryPage.Compare
    let backdrop: BackdropKind
    let replay: Int
    let sizing: StageSizing
}

/// The stage as a picture, for Share. It's taken from the window a moment after the stage
/// changes, so it holds exactly what's on screen, UIKit-drawn controls included.
@Observable @MainActor final class StageCapture {
    @ObservationIgnored var frame: CGRect = .zero
    private(set) var image: UIImage?

    func take() {
        guard frame.width > 1, frame.height > 1,
              let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first
        else { return }
        let visible = frame.intersection(window.bounds)
        guard !visible.isEmpty else { return }
        let renderer = UIGraphicsImageRenderer(bounds: CGRect(origin: .zero, size: visible.size))
        image = renderer.image { _ in
            window.drawHierarchy(in: CGRect(origin: CGPoint(x: -visible.minX, y: -visible.minY), size: window.bounds.size),
                                 afterScreenUpdates: false)
        }
    }
}

extension BackdropKind {
    var name: LocalizedStringResource {
        switch self {
        case .plain: "Plain"
        case .grouped: "Grouped"
        case .photo: "Photo"
        case .darkPhoto: "Dark Photo"
        case .busyTexture: "Busy Texture"
        case .cameraFeed: "Camera Feed"
        case .plate: "3D Plate"
        }
    }

    var systemImage: String {
        switch self {
        case .plain: "square"
        case .grouped: "square.grid.3x1.below.line.grid.1x2"
        case .photo: "photo"
        case .darkPhoto: "moon.stars"
        case .busyTexture: "square.stack.3d.down.forward"
        case .cameraFeed: "web.camera"
        case .plate: "cube.transparent"
        }
    }
}
