// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit

/// Draws a view the way a person would first see it and compares it with its reference
/// (`docs/ui/snapshot-tests.md`). The view is hosted in a window of its own on the app's scene, so
/// lists, split views, inspectors, toolbars and sheets render; its data is in place before it's
/// drawn and SwiftUI's animations are off, so the picture is the first frame after appearing
/// and nothing waits on the clock. References live in `Snapshots/` beside the test file that asserts them; a
/// missing one is recorded on the first run (commit it), a changed one fails and leaves `<name>.failed.png`
/// beside it. The app's tests and the Gallery's share this file (`TestSupport/`).
@MainActor enum Snapshot {
    /// A window to draw a screen in: its size, size classes, layout class, text size and
    /// appearance. Which ones a screen snapshots is `docs/ui/snapshot-tests.md`, "Which sizes".
    struct Layout: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        /// The horizontal size class is regular.
        let regular: Bool
        /// What views read from `\.workspaceLayout`.
        let layout: WorkspaceLayout
        var accessibilityText = false
        var dark = false
        var increasedContrast = false
        var testDescription: String { name }
        /// The text size, for SwiftUI's environment and for the window's traits.
        var textSize: DynamicTypeSize { accessibilityText ? .accessibility3 : .large }

        static let compact = Layout(name: "compact", size: CGSize(width: 393, height: 852), regular: false, layout: .compact)
        static let compactHeight = Layout(name: "compact-height", size: CGSize(width: 852, height: 393), regular: false, layout: .compact)
        static let medium = Layout(name: "medium", size: CGSize(width: 744, height: 1133), regular: true, layout: .medium)
        static let expanded = Layout(name: "expanded", size: CGSize(width: 1180, height: 820), regular: true, layout: .expanded)
        static let large = Layout(name: "large", size: CGSize(width: 1366, height: 1024), regular: true, layout: .large)
        static let compactAX = Layout(name: "compact-ax", size: compact.size, regular: false, layout: .compact, accessibilityText: true)
        static let compactDark = Layout(name: "compact-dark", size: compact.size, regular: false, layout: .compact, dark: true)
        static let expandedDark = Layout(name: "expanded-dark", size: expanded.size, regular: true, layout: .expanded, dark: true)

        /// What every screen snapshots.
        static let screen: [Layout] = [.compact, .expanded, .compactAX]
        /// Every class, for shared components and for screens that branch at each of them.
        static let every: [Layout] = [.compact, .compactHeight, .medium, .expanded, .large, .compactAX]
    }

    /// Draws `view` in `layout`: its size, size classes and appearance, with its layout class
    /// and text size in the environment. The options are `render(_:size:regular:)`'s.
    static func render(_ view: some View, in layout: Layout, scrolledToEnd: Bool = false,
                       until ready: @MainActor () -> Bool = { true },
                       then step: (@MainActor (UIWindow) async throws -> Void)? = nil) async throws -> UIImage {
        let view = view
            .environment(\.workspaceLayout, layout.layout)
            .environment(\.dynamicTypeSize, layout.textSize)
        return try await render(view, size: layout.size, regular: layout.regular, dark: layout.dark,
                                increasedContrast: layout.increasedContrast, textSize: layout.textSize,
                                scrolledToEnd: scrolledToEnd, until: { _ in ready() }, then: step)
    }

    /// Draws `view` at `size` with the given size classes and appearance.
    ///
    /// - `ready`: for content a framework makes eligible on its own schedule (TipKit's tips, an
    ///   alert a slow host presents late), the frames to wait, at most `timeout`, until it holds,
    ///   then until any presentation has finished arriving. It's given the window the picture is
    ///   drawn from, so it can look for what it waits for there and nowhere else. Everything else
    ///   should have its data before it's drawn.
    /// - `scrolledToEnd`: scrolls the tallest scroll view to its end before drawing.
    /// - `step`: runs once the view is on screen, before it's drawn.
    /// - `tint`: the window's tint, for what UIKit draws (an alert's preferred action, its fill):
    ///   the accent a `.tint(_:)` gives the view, as `.appAppearance(_:)` sets a real window's. Nil
    ///   leaves the app's AccentColor.
    /// - `textSize`: the size for what UIKit draws (a bar button's icon), as a real window gets it
    ///   from the system. The view's own comes from its environment.
    static func render(_ view: some View, size: CGSize, regular: Bool, dark: Bool = false,
                       increasedContrast: Bool = false, textSize: DynamicTypeSize? = nil, tint: UIColor? = nil, scale: CGFloat = 2, scrolledToEnd: Bool = false,
                       timeout: Duration = .seconds(5),
                       until ready: @MainActor (UIWindow) -> Bool = { _ in true },
                       then step: (@MainActor (UIWindow) async throws -> Void)? = nil) async throws -> UIImage {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        window.tintColor = tint
        // SwiftUI's animations are off; UIKit's stay on. With `UIView.setAnimationsEnabled(false)`
        // Create's camera page sometimes kept the navigation bar it hides (forge-ios#199), and
        // SwiftUI presents sheets and inspectors without animating once its own are off.
        let host = UIHostingController(rootView: view.transaction {
            $0.animation = nil
            $0.disablesAnimations = true
        })
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.verticalSizeClass = size.height < 480 ? .compact : .regular
        host.traitOverrides.userInterfaceStyle = dark ? .dark : .light
        if increasedContrast { host.traitOverrides.accessibilityContrast = .high }
        if let textSize { host.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(textSize) }
        // A presentation an earlier picture left behind (a popover still arriving when its case
        // ended) goes first, so nothing of it is mid-dismissal while this one draws.
        for leftover in scene.windows where leftover !== window {
            if let root = leftover.rootViewController { try await dismissPresentations(from: root) }
        }
        window.rootViewController = host
        // Shown but not key: in a key window an alert's text field takes the keyboard, and the
        // alert and the page move up out of the place their references hold them.
        window.isHidden = false
        defer {
            host.presentedViewController?.dismiss(animated: false)
            window.rootViewController = nil
            window.isHidden = true
        }

        // Appearing takes a few frames even without animations: the first lays the view out,
        // the next ones present what it presents (sheets, inspectors) and run its `onAppear`.
        try await frames(3)
        try await presentations(from: host, in: window)
        if !ready(window) {
            let deadline = ContinuousClock.now + timeout
            while !ready(window) && ContinuousClock.now < deadline { try await frames(1) }
            try await frames(3)
            // What it waited for may be a presentation that arrived late; let it finish arriving.
            try await presentations(from: host, in: window)
        }
        if scrolledToEnd { try await scrollToEnd(in: window) }
        if let step { try await step(window); try await frames(2) }
        // 2× rather than the simulator's 3×: under half the pixels to encode, store and compare,
        // and still sharp enough to catch a moved hairline. The Gallery's matrix, hundreds of
        // pictures, draws at 1×.
        let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        format.scale = scale
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        // Dismissed here, where it can be waited for: UIKit ignores a dismissal while the
        // presentation is still arriving, and `defer` can't wait.
        try await dismissPresentations(from: host)
        return image
    }

    /// At most this many frames for a presentation to arrive or leave: about two seconds at 60 Hz,
    /// longer on a slow machine, whose frames are longer too.
    private static let presentationFrames = 120
    /// Frames in a row with nothing arriving or leaving before a presentation counts as done:
    /// SwiftUI asks UIKit to present a frame or two after `onAppear`, later on a slow runner.
    private static let settledFrames = 6
    /// The same, while nothing is presented yet: a slow runner can take longer than
    /// `settledFrames` to start a presentation asked for on appear.
    private static let settledFramesBeforeAny = 15

    /// Waits for what `controller` presents (alerts, dialogs, popovers, sheets) to finish
    /// arriving, all the way up the chain: UIKit animates them whatever SwiftUI's transaction
    /// says, and a slow machine starts the animation late, so a coordinator may not exist yet
    /// when the wait begins. An alert's transition ends before its dimming and the page's tint
    /// have finished fading, so the window's layers must be still too. Done once the chain has
    /// stayed put, with nothing animating, for `settledFrames` frames.
    private static func presentations(from controller: UIViewController, in window: UIWindow) async throws {
        var settled = 0
        var last: [ObjectIdentifier] = []
        for _ in 0..<presentationFrames {
            let chain = presented(from: controller)
            let moving = chain.contains { $0.isBeingPresented || $0.isBeingDismissed || $0.transitionCoordinator != nil }
                || isAnimating(window.layer)
            let ids = chain.map(ObjectIdentifier.init)
            settled = moving || ids != last ? 0 : settled + 1
            last = ids
            if settled >= (chain.isEmpty ? settledFramesBeforeAny : settledFrames) { return }
            try await frames(1)
        }
    }

    /// Dismisses what `controller` presents, without animating, and waits until it's gone: a
    /// presentation still arriving is let finish first, since UIKit ignores a dismissal then.
    static func dismissPresentations(from controller: UIViewController) async throws {
        for _ in 0..<presentationFrames {
            guard controller.presentedViewController != nil else { return }
            let moving = presented(from: controller).contains {
                $0.isBeingPresented || $0.isBeingDismissed || $0.transitionCoordinator != nil
            }
            if !moving { controller.dismiss(animated: false) }
            try await frames(1)
        }
    }

    /// Whether a layer under `layer` is running an animation that ends: a spinner's endless one
    /// never settles, so it doesn't count.
    private static func isAnimating(_ layer: CALayer) -> Bool {
        let ending = layer.animationKeys()?.contains { key in
            guard let animation = layer.animation(forKey: key) else { return false }
            return animation.repeatCount < .greatestFiniteMagnitude && animation.repeatDuration < .greatestFiniteMagnitude
        } ?? false
        return ending || (layer.sublayers?.contains(where: isAnimating) ?? false)
    }

    /// The controllers presented from `controller`, bottom first.
    private static func presented(from controller: UIViewController) -> [UIViewController] {
        var chain: [UIViewController] = []
        var next = controller.presentedViewController
        while let shown = next { chain.append(shown); next = shown.presentedViewController }
        return chain
    }

    /// Waits for the screen's next `count` frames.
    static func frames(_ count: Int) async throws {
        for _ in 0..<count {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                FrameWaiter(done).start()
            }
        }
        try Task.checkCancellation()
    }

    /// Scrolls the tallest scrolling view to its end. A lazy page grows as it scrolls, so it
    /// goes on until the end stays put.
    private static func scrollToEnd(in window: UIWindow) async throws {
        let page = try #require(scrollViews(in: window).filter { $0.contentSize.height > $0.bounds.height }
            .max { $0.bounds.height < $1.bounds.height })
        var height = -1.0
        for _ in 0..<10 where page.contentSize.height != height {
            height = page.contentSize.height
            let end = CGPoint(x: 0, y: max(0, height - page.bounds.height + page.adjustedContentInset.bottom))
            page.setContentOffset(end, animated: false)
            try await frames(2)
        }
    }

    private static func scrollViews(in view: UIView) -> [UIScrollView] {
        (view as? UIScrollView).map { [$0] } ?? [] + view.subviews.flatMap(scrollViews)
    }

    // MARK: Comparing

    /// `Snapshots/` beside the test file `file`.
    nonisolated static func directory(for file: StaticString) -> URL {
        URL(fileURLWithPath: "\(file)").deletingLastPathComponent().appendingPathComponent("Snapshots")
    }

    /// How a picture is compared with its reference (`docs/ui/snapshot-tests.md`, "How a picture is compared").
    enum Comparison: Sendable, Equatable {
        /// Fails when more than `share` of the pixels differ noticeably (any channel by more
        /// than 8 of 255). The Gallery's check, at 0.02.
        case pixelShare(Double)
        /// Fails when any `size`×`size`-pixel square of the picture holds more than
        /// `pixelsPerTile` noticeably differing pixels. A change that means something (a color,
        /// a row, a line of text) changes many pixels in one place; rendering noise doesn't.
        case tiles(size: Int, pixelsPerTile: Int)

        /// The app's check.
        static let strict = Comparison.tiles(size: 16, pixelsPerTile: 8)
    }

    /// Compares `image` with `Snapshots/<name>.png` beside the calling test file, by `comparison`.
    static func assert(_ image: UIImage, named name: String, comparison: Comparison = .pixelShare(0.02),
                       file: StaticString = #filePath) throws {
        let png = try #require(image.pngData())
        let folder = directory(for: file)
        let reference = folder.appendingPathComponent("\(name).png")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let recorded = try? Data(contentsOf: reference), let old = UIImage(data: recorded) else {
            try png.write(to: reference)
            print("Recorded snapshot \(reference.path)")
            return
        }
        // The same picture encodes to the same bytes: most runs end here, without decoding either.
        if recorded == png { return }
        switch Self.compare(old, image, by: comparison) {
        case .matches(let noise):
            // Not byte for byte: how close it came, to keep `.strict`'s numbers honest.
            print("Snapshot \(name) matches its reference; \(noise)")
        case .differs(let why):
            let failed = folder.appendingPathComponent("\(name).failed.png")
            try png.write(to: failed)
            Issue.record("\(name) differs from its reference: \(why); see \(failed.lastPathComponent)")
        }
    }

    /// What comparing two pictures found: a match, with what differed below the limit, or a
    /// difference, with where.
    enum Outcome: Equatable {
        case matches(String)
        case differs(String)
    }

    /// Why `b` fails to match `a` by `comparison`, or nil when it matches.
    static func mismatch(_ a: UIImage, _ b: UIImage, comparison: Comparison) -> String? {
        if case .differs(let why) = compare(a, b, by: comparison) { why } else { nil }
    }

    /// Compares `b` with `a`, its reference, by `comparison`.
    static func compare(_ a: UIImage, _ b: UIImage, by comparison: Comparison) -> Outcome {
        guard let ca = a.cgImage, let cb = b.cgImage else { return .differs("a picture has no bitmap") }
        guard ca.width == cb.width, ca.height == cb.height else {
            return .differs("its size is \(cb.width)×\(cb.height) pixels, the reference's \(ca.width)×\(ca.height)")
        }
        let (pa, pb) = (pixels(ca), pixels(cb))
        switch comparison {
        case .pixelShare(let limit):
            let difference = share(differing: pa, pb)
            let words = "\(Int(difference * 100)) % of pixels differ"
            return difference > limit ? .differs(words) : .matches(words)
        case .tiles(let size, let limit):
            let found = tiles(differing: pa, pb, width: ca.width, size: size)
            // A reference read from disk has a scale of 1; the drawn picture knows its own.
            let scale = max(a.scale, b.scale)
            let changed = found.counts.filter { $0 > limit }.count
            guard changed > 0, let first = found.counts.firstIndex(where: { $0 > limit }) else {
                return .matches("its most changed \(size)-pixel square has \(found.counts.max() ?? 0) differing pixels")
            }
            let x = Double(first % found.columns * size) / scale, y = Double(first / found.columns * size) / scale
            return .differs("\(changed) of its \(size)-pixel squares changed (more than \(limit) pixels each), "
                + "the first at x \(Int(x)), y \(Int(y)) points")
        }
    }

    /// RGBA bytes of `c` at its own size.
    static func pixels(_ c: CGImage) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: c.width * c.height * 4)
        let ctx = CGContext(data: &data, width: c.width, height: c.height, bitsPerComponent: 8, bytesPerRow: c.width * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.draw(c, in: CGRect(x: 0, y: 0, width: c.width, height: c.height))
        return data
    }

    /// The share of pixels where any colour channel differs by more than 8 of 255. Optimized
    /// even in Debug builds: a picture has millions of pixels.
    @_optimize(speed)
    nonisolated static func share(differing a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, a.count >= 4 else { return 1 }
        if a == b { return 0 }
        var differing = 0
        a.withUnsafeBufferPointer { pa in
            b.withUnsafeBufferPointer { pb in
                var i = 0
                while i < pa.count {
                    if abs(Int(pa[i]) - Int(pb[i])) > 8 || abs(Int(pa[i + 1]) - Int(pb[i + 1])) > 8
                        || abs(Int(pa[i + 2]) - Int(pb[i + 2])) > 8 { differing += 1 }
                    i += 4
                }
            }
        }
        return Double(differing) / Double(a.count / 4)
    }

    /// How many pixels differ noticeably (any channel by more than 8 of 255) in each
    /// `size`×`size` square of two pictures `width` pixels wide, row by row; the last row and
    /// column of squares may be smaller. Optimized even in Debug builds.
    @_optimize(speed)
    nonisolated static func tiles(differing a: [UInt8], _ b: [UInt8], width: Int, size: Int) -> (counts: [Int], columns: Int) {
        precondition(size > 0 && width > 0 && a.count == b.count && a.count % (width * 4) == 0)
        let height = a.count / (width * 4)
        let columns = (width + size - 1) / size, rows = (height + size - 1) / size
        var counts = [Int](repeating: 0, count: columns * rows)
        if a == b { return (counts, columns) }
        a.withUnsafeBufferPointer { pa in
            b.withUnsafeBufferPointer { pb in
                for y in 0..<height {
                    let row = y * width * 4, tileRow = y / size * columns
                    for x in 0..<width {
                        let i = row + x * 4
                        if abs(Int(pa[i]) - Int(pb[i])) > 8 || abs(Int(pa[i + 1]) - Int(pb[i + 1])) > 8
                            || abs(Int(pa[i + 2]) - Int(pb[i + 2])) > 8 { counts[tileRow + x / size] += 1 }
                    }
                }
            }
        }
        return (counts, columns)
    }
}

/// Resumes once, on the screen's next frame.
@MainActor private final class FrameWaiter: NSObject {
    private var done: CheckedContinuation<Void, Never>?
    private var link: CADisplayLink?

    init(_ done: CheckedContinuation<Void, Never>) { self.done = done }

    func start() {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick() {
        link?.invalidate()
        link = nil
        done?.resume()
        done = nil
    }
}
