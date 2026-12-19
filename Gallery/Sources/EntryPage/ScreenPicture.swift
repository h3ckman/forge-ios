// SPDX-License-Identifier: AGPL-3.0-only
import CryptoKit
import ForgeUI
import MachO
import SwiftUI
import UIKit

/// A whole-screen entry (tab bars, split views, navigation, presentations) drawn as a picture
/// of itself. Live inside the Gallery's own navigation, its bars and titles would join the
/// Gallery's; so it's drawn in a window of its own, behind the app, the way the snapshot tests
/// draw it, and runs live in Try It. The window shares the scene, so the Environment
/// sheet's appearance, text size, contrast and direction reach it. Until the picture is ready
/// the frame prints itself in (`PrintingPlaceholder`).
struct ScreenPicture: View {
    let entry: GalleryEntry
    let context: EntryContext
    var presents = false
    var colorScheme: ColorScheme?
    var size = CGSize(width: 393, height: 852)
    /// Pixels per point. Cards are shown at half the picture's width or less, so they ask for less.
    var scale: CGFloat = 2
    /// The part of the window the picture shows, and at what size (`PictureFraming`).
    var framing: PictureFraming = .whole

    @Environment(\.colorScheme) private var currentScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var weight
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.forgeMotion) private var motion
    /// The look the picture is drawn in: Tune's, or a Compare side's.
    @Environment(\.galleryLook) private var look
    @Environment(TypeLab.self) private var typeLab: TypeLab?
    @Environment(\.screenRenderer) private var renderer
    @State private var drawn: (key: String, image: UIImage)?

    var body: some View {
        let key = key
        let output = framing.output(for: size)
        // A picture already in memory shows at once, so a card scrolled back into view never
        // prints itself again.
        let image = drawn?.key == key ? drawn?.image : renderer?.cached(key)
        // Framed by the size asked for, not the picture's pixels: at 1.5× a width rounds to a
        // whole pixel, and a card whose height moved by a fraction when its picture arrived
        // would lay the lazy grid out again.
        ZStack {
            if let image {
                Image(uiImage: image).resizable()
                    .transition(.opacity)
            } else {
                Backdrop(entry.backdrop)
                    .overlay { PrintingPlaceholder(in: .rect, layers: max(8, Int(output.height / 28))).padding(Tokens.Spacing.s) }
                    .transition(.opacity)
            }
        }
        .aspectRatio(output.width / output.height, contentMode: .fit)
        .paced(.forge(duration: Tokens.Motion.Duration.standard), value: image == nil)
        .task(id: key) {
            guard image == nil, let renderer else { return }
            let focus = PictureFocus()
            let framing = framing
            let picture = await renderer.image(key: key, size: size, output: output, scale: scale,
                                               dark: (colorScheme ?? currentScheme) == .dark, tint: look.tint, presents: presents,
                                               region: { framing.region(in: $0, safeTop: $1, focus: focus) }) {
                // The backdrop is part of the picture, so a short entry keeps its stage around it.
                AnyView(ZStack {
                    Backdrop(entry.backdrop)
                    entry.view(context)
                        .reportsEntryFrame()
                        .onStage(entry.stage, padding: entry.stage.isScreen ? 0 : Tokens.Spacing.l)
                }
                    .environment(\.pictureFocus, focus)
                    .environment(\.presentsOnAppear, presents)
                    .environment(\.dynamicTypeSize, typeSize)
                    .environment(\.layoutDirection, direction)
                    .environment(\.forgeMotion, motion)
                    .environment(\.isGalleryThumbnail, !presents)
                    .galleryLook(look)
                    .typeLabIfPresent(typeLab))
            }
            if let picture { drawn = (key, picture) }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(entry.name))
    }

    /// Everything the picture depends on. The disk cache adds the app's build.
    private var key: String {
        [entry.id, context.variant, context.state.rawValue, "\(context.values)", context.sample.rawValue, "\(presents)",
         "\(colorScheme ?? currentScheme)", "\(contrast)", "\(String(describing: weight))", "\(typeSize)", "\(motion.reduced)",
         "\(direction)", look.key, conditionsKey, typeLab?.signature ?? "no-type-lab",
         "\(Int(size.width))x\(Int(size.height))@\(scale)", framing.key].joined(separator: "|")
    }

    /// The sample conditions by value; a region by its identifier.
    private var conditionsKey: String {
        let c = context.conditions
        return [c.density.rawValue, "\(c.length)", "\(c.temperature)", c.region?.identifier ?? "device", "\(c.offline)"]
            .joined(separator: ",")
    }
}


/// Draws views in windows of their own, behind the app's, and keeps the pictures: in memory up
/// to a budget, and on disk until the app's build changes.
///
/// - Nothing is drawn before the app's own first frame: a visible window, even one behind the
///   app, is laid out in the same commit and would hold that frame back.
/// - The newest request goes first, so the cards on screen are drawn before the ones the lazy
///   stack made earlier; a card that leaves the screen before its turn is dropped.
/// - A few windows are open at once, so their waits overlap; drawing itself is on the main
///   thread, so the number stays small.
@MainActor final class ScreenRenderer {
    static let shared = ScreenRenderer()

    private let memory = NSCache<NSString, UIImage>()
    private let disk = PictureDiskCache()
    private var waiting: [Waiter] = []
    private var scrolledAt: ContinuousClock.Instant?
    private var drawing = 0
    /// Requests being answered, from disk or by drawing.
    private var pending = 0 {
        didSet { if pending == 0 { settled = GalleryPerformance.sinceLaunch } }
    }
    /// When the last request was answered, in milliseconds since launch.
    private(set) var settled = 0
    private var firstFrameShown = false
    private static let windowsAtOnce = 3
    private static let stillness = Duration.milliseconds(150)

    private struct Waiter {
        let id: UUID
        let resume: CheckedContinuation<Bool, Never>
    }

    private init() {
        // About twenty whole-screen pictures at 2×; NSCache also lets go under memory pressure.
        memory.totalCostLimit = 96 * 1024 * 1024
    }

    /// A picture already in memory, for drawing it without a wait.
    func cached(_ key: String) -> UIImage? { memory.object(forKey: key as NSString) }

    /// The picture for `key`: from memory, from disk, or drawn. Nil when the caller's task is
    /// cancelled first.
    /// The window is `size`; the picture is `output` (the window's size unless given), showing
    /// `region` of the window (all of it unless given), which is asked once the view is laid out,
    /// with the window's size and its top safe-area inset.
    func image(key: String, size: CGSize, output: CGSize? = nil, scale: CGFloat, dark: Bool, tint: Color? = nil, presents: Bool,
               region: (@MainActor (CGSize, CGFloat) -> CGRect)? = nil, view: () -> AnyView) async -> UIImage? {
        if let picture = cached(key) { RenderStats.shared.hitMemory(); return picture }
        pending += 1
        defer { pending -= 1 }
        if let picture = await disk.image(for: key, scale: scale) {
            RenderStats.shared.hitDisk()
            keep(picture, for: key)
            await stillness()
            return picture
        }
        guard await turn() else { RenderStats.shared.cancel(); return nil }
        defer { finished() }
        if let picture = cached(key) { return picture }
        guard let picture = await draw(size: size, output: output ?? size, scale: scale, dark: dark, tint: tint, presents: presents,
                                       region: region, view: view()) else { return nil }
        keep(picture, for: key)
        disk.store(picture, for: key)
        await stillness()
        return picture
    }

    /// A collection of pictures moved. New pictures, from disk or drawn, wait until it has been
    /// still for a moment: drawing on the main thread would make the scrolling stutter, and a
    /// card swapping its placeholder for a picture while a lazy grid moved held the main thread
    /// for seconds (`docs/ui/gallery.md`, "Performance"). Pictures already in memory show at once.
    func scrolled() { scrolledAt = .now }

    private func stillness() async {
        while let scrolledAt, ContinuousClock.now - scrolledAt < Self.stillness, !Task.isCancelled {
            try? await Task.sleep(for: Self.stillness)
        }
    }

    /// Returns once nothing has been queued or drawn for a moment, with when the last picture
    /// arrived (milliseconds since launch).
    @discardableResult func waitUntilIdle() async -> Int {
        var quiet = 0
        while quiet < 6 {
            try? await Task.sleep(for: .milliseconds(50))
            quiet = pending > 0 ? 0 : quiet + 1
        }
        return settled
    }

    private func keep(_ picture: UIImage, for key: String) {
        let pixels = picture.size.width * picture.scale * picture.size.height * picture.scale
        memory.setObject(picture, forKey: key as NSString, cost: Int(pixels) * 4)
    }

    /// Waits for a window to be free; false when the task was cancelled while it waited.
    private func turn() async -> Bool {
        if !firstFrameShown {
            await Self.nextFrame()
            firstFrameShown = true
        }
        await stillness()
        if Task.isCancelled { return false }
        if drawing < Self.windowsAtOnce && waiting.isEmpty {
            drawing += 1
            return true
        }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiting.append(Waiter(id: id, resume: continuation))
            }
        } onCancel: {
            Task { @MainActor in self.drop(id) }
        }
    }

    private func drop(_ id: UUID) {
        guard let index = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: index).resume.resume(returning: false)
    }

    private func finished() {
        if let next = waiting.popLast() {
            next.resume.resume(returning: true)
        } else {
            drawing -= 1
            if drawing == 0 { RenderStats.shared.idle() }
        }
    }

    private func draw(size: CGSize, output: CGSize, scale: CGFloat, dark: Bool, tint: Color?, presents: Bool,
                      region: (@MainActor (CGSize, CGFloat) -> CGRect)?, view: AnyView) async -> UIImage? {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return nil }
        let signpost = GalleryPerformance.signposter.beginInterval("Render", id: GalleryPerformance.signposter.makeSignpostID())
        let clock = ContinuousClock()
        var start = clock.now
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        // Below the app's own window, which covers it: it's drawn, never seen.
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue - 1)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        // What UIKit draws (an alert's buttons, a sheet's controls) takes the look's accent, as the
        // app's own windows do through `.appAppearance(_:)`.
        window.tintColor = tint.map(UIColor.init)
        window.isUserInteractionEnabled = false
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = size.width >= WorkspaceLayout.mediumMinWidth ? .regular : .compact
        window.rootViewController = host
        window.isHidden = false
        var mainThread = clock.now - start
        defer {
            host.presentedViewController?.dismiss(animated: false)
            window.rootViewController = nil
            window.isHidden = true
        }
        // Long enough for its layout, and when it presents on appearing, for that to arrive.
        try? await Task.sleep(for: .milliseconds(presents ? 650 : 200))
        // Cut short, the layout may not have arrived: drawing now would keep a half-made picture.
        guard !Task.isCancelled else {
            GalleryPerformance.signposter.endInterval("Render", signpost)
            RenderStats.shared.cancel()
            return nil
        }
        start = clock.now
        let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        format.scale = scale
        // The region, scaled to fill the picture: the whole window is drawn, shifted and
        // scaled so only the region lands inside the picture's bounds.
        let shown = region?(size, window.safeAreaInsets.top) ?? window.bounds
        let zoom = output.width / shown.width
        let frame = CGRect(x: -shown.minX * zoom, y: -shown.minY * zoom, width: size.width * zoom, height: size.height * zoom)
        let picture = UIGraphicsImageRenderer(bounds: CGRect(origin: .zero, size: output), format: format).image { _ in
            // The window has been on screen (behind the app) since it was shown, so its last
            // frame is current and needn't be committed again.
            _ = window.drawHierarchy(in: frame, afterScreenUpdates: false)
        }
        mainThread += clock.now - start
        GalleryPerformance.signposter.endInterval("Render", signpost)
        RenderStats.shared.rendered(mainThread: mainThread)
        return picture
    }

    /// Returns after the next frame has been committed.
    private static func nextFrame() async {
        await withCheckedContinuation { continuation in
            FrameWaiter.wait { continuation.resume() }
        }
    }
}

/// Calls back once, on the display link's second tick: by then the frame in progress when it
/// was asked has reached the screen.
@MainActor private final class FrameWaiter: NSObject {
    private static var waiters: Set<FrameWaiter> = []
    private var link: CADisplayLink?
    private var ticks = 0
    private let done: () -> Void

    private init(_ done: @escaping () -> Void) { self.done = done }

    static func wait(_ done: @escaping () -> Void) {
        let waiter = FrameWaiter(done)
        waiters.insert(waiter)
        waiter.link = CADisplayLink(target: waiter, selector: #selector(tick))
        waiter.link?.add(to: .main, forMode: .common)
    }

    @objc private func tick() {
        ticks += 1
        guard ticks >= 2 else { return }
        link?.invalidate()
        link = nil
        Self.waiters.remove(self)
        done()
    }
}

private extension View {
    /// The Type lab's overrides, which reach the offscreen window only through the view drawn in it.
    @ViewBuilder func typeLabIfPresent(_ lab: TypeLab?) -> some View {
        if let lab { typeLab(lab) } else { self }
    }
}

extension View {
    /// Holds back drawing new pictures while this scroll view moves (`ScreenRenderer.scrolled()`).
    func drawsPicturesWhenStill() -> some View {
        modifier(DrawsPicturesWhenStill())
    }
}

private struct DrawsPicturesWhenStill: ViewModifier {
    @Environment(\.screenRenderer) private var renderer

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { old, new in
            if abs(new - old) > 0.5 { renderer?.scrolled() }
        }
    }
}

extension EnvironmentValues {
    /// The Gallery's one `ScreenRenderer`, set at the app's root.
    @Entry var screenRenderer: ScreenRenderer? = nil
}

/// Pictures as HEIC files in Caches, one folder per build of the app, so a second launch draws
/// its cards at once and a new build never shows an old picture. Off the main thread: reads one
/// at a time, skipped once their card has gone, so a fast scroll doesn't start a decode for
/// every card it passes; writes in the background. Folders from other builds are removed on
/// the first use.
actor PictureDiskCache {
    private let folder: URL

    init() {
        let root = URL.cachesDirectory.appending(path: "GalleryPictures", directoryHint: .isDirectory)
        let build = Self.buildID
        folder = root.appending(path: build, directoryHint: .isDirectory)
        let folder = folder
        Task.detached(priority: .utility) {
            let manager = FileManager.default
            try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
            for old in (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            where old.lastPathComponent != build {
                try? manager.removeItem(at: old)
            }
        }
    }

    func image(for key: String, scale: CGFloat) async -> UIImage? {
        guard !Task.isCancelled, let data = try? Data(contentsOf: file(for: key)),
              let image = UIImage(data: data, scale: scale), !Task.isCancelled else { return nil }
        // Decoded here, into the same kind of bitmap a drawn picture is: a file-backed image
        // would be decoded on the main thread when it's first shown.
        let format = UIGraphicsImageRendererFormat.preferred()
        format.scale = scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }
    }

    nonisolated func store(_ picture: UIImage, for key: String) {
        let file = file(for: key)
        Task.detached(priority: .utility) {
            guard let data = picture.heicData() ?? picture.pngData() else { return }
            try? data.write(to: file, options: .atomic)
        }
    }

    private nonisolated func file(for key: String) -> URL {
        let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appending(path: name).appendingPathExtension("heic")
    }

    /// The UUID the linker gave the image holding this code: it changes with every build, so
    /// a picture drawn by one build is never shown by another (version numbers don't change
    /// between development builds).
    nonisolated static let buildID: String = {
        let header = #dsohandle.assumingMemoryBound(to: mach_header_64.self)
        var command = UnsafeRawPointer(header).advanced(by: MemoryLayout<mach_header_64>.size)
        for _ in 0..<header.pointee.ncmds {
            let load = command.assumingMemoryBound(to: load_command.self).pointee
            if load.cmd == LC_UUID {
                return UUID(uuid: command.assumingMemoryBound(to: uuid_command.self).pointee.uuid).uuidString
            }
            command = command.advanced(by: Int(load.cmdsize))
        }
        return Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
    }()
}
