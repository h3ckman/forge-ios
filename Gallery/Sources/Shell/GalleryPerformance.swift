// SPDX-License-Identifier: AGPL-3.0-only
import Darwin
import Foundation
import OSLog
import QuartzCore
import SwiftUI

/// The Gallery's performance marks (`docs/ui/gallery.md`, "Performance"): signpost intervals for
/// Instruments' Points of Interest, and a log line with each number, so a run on the simulator
/// can be read with `log show` as well as in Instruments.
///
/// - `Launch`: from the process starting to Browse's first frame.
/// - `Render`: each card picture drawn in its offscreen window.
/// - `Scroll`: Browse scrolled to its end, until the last card's picture is drawn.
enum GalleryPerformance {
    static let subsystem = Bundle.main.bundleIdentifier ?? "gallery"
    static let signposter = OSSignposter(subsystem: subsystem, category: .pointsOfInterest)
    static let log = Logger(subsystem: subsystem, category: "Performance")

    /// `-GalleryMeasureScroll`: once the first cards are drawn, Browse scrolls itself to its end
    /// at a steady flick's speed (a fifth of a screen every 50 ms), so the scroll numbers are the
    /// same from run to run.
    static let measuresScroll = ProcessInfo.processInfo.arguments.contains("-GalleryMeasureScroll")

    /// When the kernel started the process, so launch includes the time before `main`.
    static let processStart: Date = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return Date() }
        let start = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000)
    }()

    /// Milliseconds since the process started.
    static var sinceLaunch: Int { Int(Date().timeIntervalSince(processStart) * 1000) }

    @MainActor private static var launchState: OSSignpostIntervalState?
    @MainActor private static var launchEnded = false

    /// Called as early as the app's code runs: opens the `Launch` interval.
    @MainActor static func appStarted() {
        guard launchState == nil else { return }
        launchState = signposter.beginInterval("Launch")
        log.notice("perf launch.main \(sinceLaunch, privacy: .public) ms")
    }

    /// Called from Browse's first frame: closes `Launch`.
    @MainActor static func firstBrowseFrame() {
        guard !launchEnded else { return }
        launchEnded = true
        if let launchState { signposter.endInterval("Launch", launchState) }
        log.notice("perf launch.firstBrowseFrame \(sinceLaunch, privacy: .public) ms")
    }
}

/// Running totals for the card pictures, logged whenever the renderer runs out of work.
@MainActor final class RenderStats {
    static let shared = RenderStats()
    private(set) var renders = 0
    private(set) var cacheHits = 0
    private(set) var diskHits = 0
    private(set) var cancelled = 0
    private var mainThreadTotal: Duration = .zero
    private var mainThreadMax: Duration = .zero
    private var idleReports = 0

    func rendered(mainThread: Duration) {
        renders += 1
        mainThreadTotal += mainThread
        mainThreadMax = max(mainThreadMax, mainThread)
    }

    func hitMemory() { cacheHits += 1 }
    func hitDisk() { diskHits += 1 }
    func cancel() { cancelled += 1 }

    /// The renderer has nothing queued.
    func idle() {
        idleReports += 1
        let mean = renders > 0 ? mainThreadTotal / renders : .zero
        GalleryPerformance.log.notice("""
            perf render.idle \(self.idleReports, privacy: .public) at \(GalleryPerformance.sinceLaunch, privacy: .public) ms: \
            \(self.renders, privacy: .public) drawn, \(self.diskHits, privacy: .public) from disk, \
            \(self.cacheHits, privacy: .public) from memory, \(self.cancelled, privacy: .public) cancelled; \
            main thread \(Self.ms(mean), privacy: .public) ms mean, \(Self.ms(self.mainThreadMax), privacy: .public) ms max, \
            \(Self.ms(self.mainThreadTotal), privacy: .public) ms total
            """)
    }

    static func ms(_ duration: Duration) -> Int {
        Int(duration.components.seconds * 1000) + Int(duration.components.attoseconds / 1_000_000_000_000_000)
    }
}

extension View {
    /// Marks Browse's first frame and, under `-GalleryMeasureScroll`, scrolls it to its end and
    /// logs how long until the last card's picture is drawn. Apply it to
    /// Browse's `ScrollView`.
    func measuresBrowse() -> some View { modifier(MeasuresBrowse()) }
}

private struct MeasuresBrowse: ViewModifier {
    @State private var position = ScrollPosition(edge: .top)
    @State private var geometry = ScrollGeometry?.none

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: ScrollGeometry.self) { $0 } action: { _, new in geometry = new }
            // DispatchQueue.main.async runs after this run-loop turn, once the frame commits;
            // Task.yield() can't promise that.
            .onAppear { DispatchQueue.main.async { GalleryPerformance.firstBrowseFrame() } }
            .task {
                guard GalleryPerformance.measuresScroll else { return }
                let firstCards = await ScreenRenderer.shared.waitUntilIdle()
                GalleryPerformance.log.notice("perf browse.firstCardsDrawn \(firstCards, privacy: .public) ms")
                let frames = FrameMonitor()
                let signpost = GalleryPerformance.signposter.beginInterval("Scroll")
                let clock = ContinuousClock()
                let start = clock.now
                let startedAt = GalleryPerformance.sinceLaunch
                var steps = 0
                var target = geometry?.contentOffset.y ?? 0
                // The end moves as the lazy stack lays out more cards, so it's read at each step.
                while let geometry, steps < 2000 {
                    let end = geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height
                    if target >= end { break }
                    target = min(end, target + geometry.containerSize.height * 0.2)
                    position.scrollTo(y: target)
                    steps += 1
                    try? await Task.sleep(for: .milliseconds(50))
                }
                let reachedEnd = clock.now - start
                let lastCard = await ScreenRenderer.shared.waitUntilIdle()
                GalleryPerformance.signposter.endInterval("Scroll", signpost)
                let (frameCount, hitches, longest) = frames.stop()
                GalleryPerformance.log.notice("""
                    perf browse.scroll \(steps, privacy: .public) steps, end reached \(RenderStats.ms(reachedEnd), privacy: .public) ms, \
                    last card drawn \(max(lastCard - startedAt, RenderStats.ms(reachedEnd)), privacy: .public) ms; \(frameCount, privacy: .public) frames, \
                    \(hitches, privacy: .public) longer than 50 ms, longest \(longest, privacy: .public) ms
                    """)
            }
    }
}

/// Counts frames and the long ones (over 50 ms: three or more missed at 60 Hz) while it runs.
@MainActor private final class FrameMonitor: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private var frames = 0
    private var hitches = 0
    private var longest: CFTimeInterval = 0

    override init() {
        super.init()
        link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        if let last {
            let gap = link.timestamp - last
            frames += 1
            longest = max(longest, gap)
            if gap > 0.05 { hitches += 1 }
        }
        last = link.timestamp
    }

    func stop() -> (frames: Int, hitches: Int, longest: Int) {
        link?.invalidate()
        link = nil
        return (frames, hitches, Int(longest * 1000))
    }
}
