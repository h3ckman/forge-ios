// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// A whole-screen entry (tab bars, split views, navigation, presentations) drawn as a picture
/// of itself. Live inside the Gallery's own navigation, its bars and titles would join the
/// Gallery's; so it's drawn in a window of its own, behind the app, the way the snapshot tests
/// draw it, and runs live in Full Screen. The window shares the scene, so the Environment
/// sheet's appearance, text size, contrast and direction reach it.
struct ScreenPicture: View {
    let entry: GalleryEntry
    let context: EntryContext
    var presents = false
    var colorScheme: ColorScheme?
    var tint: Color?
    var size = CGSize(width: 393, height: 852)

    @Environment(\.colorScheme) private var currentScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.forgeMotion) private var motion
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                Backdrop(entry.backdrop).overlay { ProgressView() }
                    .aspectRatio(size.width / size.height, contentMode: .fit)
            }
        }
        .task(id: key) {
            image = await ScreenRenderer.shared.image(key: key, size: size, dark: (colorScheme ?? currentScheme) == .dark,
                                                      presents: presents) {
                // The backdrop is part of the picture, so a short entry keeps its stage around it.
                AnyView(ZStack {
                    Backdrop(entry.backdrop)
                    entry.view(context).padding(entry.stage.isScreen ? 0 : Tokens.Spacing.l)
                }
                    .environment(\.presentsOnAppear, presents)
                    .environment(\.dynamicTypeSize, typeSize)
                    .environment(\.layoutDirection, direction)
                    .environment(\.forgeMotion, motion)
                    .environment(\.isGalleryThumbnail, !presents)
                    .tint(tint))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(entry.name))
    }

    private var key: String {
        [entry.id, context.variant, context.state.rawValue, "\(context.values)", context.sample.rawValue, "\(presents)",
         "\(colorScheme ?? currentScheme)", "\(typeSize)", "\(motion.reduced)", "\(direction)", tint.map { "\($0)" } ?? "system",
         "\(Int(size.width))x\(Int(size.height))"].joined(separator: "|")
    }
}

/// Draws views in a window of their own, behind the app's, and keeps the pictures.
@MainActor final class ScreenRenderer {
    static let shared = ScreenRenderer()
    private var pictures: [String: UIImage] = [:]
    private var queue: [CheckedContinuation<Void, Never>] = []
    private var busy = false

    /// Returns once nothing has been queued or drawn for a moment.
    func waitUntilIdle() async {
        var quiet = 0
        while quiet < 6 {
            try? await Task.sleep(for: .milliseconds(50))
            quiet = busy || !queue.isEmpty ? 0 : quiet + 1
        }
    }

    func image(key: String, size: CGSize, dark: Bool, presents: Bool, view: () -> AnyView) async -> UIImage? {
        if let picture = pictures[key] { RenderStats.shared.hitMemory(); return picture }
        // One window at a time, so drawing many cards doesn't pile windows up.
        if busy { await withCheckedContinuation { queue.append($0) } }
        busy = true
        defer {
            busy = false
            if !queue.isEmpty { queue.removeFirst().resume() } else { RenderStats.shared.idle() }
        }
        if let picture = pictures[key] { return picture }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return nil }
        let signpost = GalleryPerformance.signposter.beginInterval("Render", id: GalleryPerformance.signposter.makeSignpostID())
        let clock = ContinuousClock()
        var mainThread = Duration.zero
        var start = clock.now
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        // Below the app's own window, which covers it: it's drawn, never seen.
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue - 1)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        window.isUserInteractionEnabled = false
        let host = UIHostingController(rootView: view())
        host.traitOverrides.horizontalSizeClass = size.width >= WorkspaceLayout.mediumMinWidth ? .regular : .compact
        window.rootViewController = host
        window.isHidden = false
        mainThread += clock.now - start
        defer {
            host.presentedViewController?.dismiss(animated: false)
            window.rootViewController = nil
            window.isHidden = true
        }
        // Long enough for its layout, and when it presents on appearing, for that to arrive.
        try? await Task.sleep(for: .milliseconds(presents ? 650 : 200))
        start = clock.now
        let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        format.scale = 2
        let picture = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        mainThread += clock.now - start
        GalleryPerformance.signposter.endInterval("Render", signpost)
        RenderStats.shared.rendered(mainThread: mainThread)
        pictures[key] = picture
        return picture
    }
}
