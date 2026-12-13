// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ModelViewer
@testable import Forge

/// The Workspace at every layout class (forge docs/ui-design.md, "Testing all sizes"), drawn
/// in a real window so lists, split views, inspectors, and sheets render. The 3D canvas is a
/// placeholder (RealityKit doesn't draw offscreen). References live in `Snapshots/` next to
/// this file; a missing one is recorded on the first run (commit it), a changed one fails.
@Suite("Workspace snapshots", .serialized) @MainActor struct WorkspaceSnapshotTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        let regular: Bool
        var accessibilityText = false
        var sliced = false
        var empty = false
        var testDescription: String { name }
    }

    nonisolated static let cases: [Case] = [
        Case(name: "compact", size: CGSize(width: 393, height: 852), regular: false),
        Case(name: "compact-height", size: CGSize(width: 852, height: 393), regular: false),
        Case(name: "medium", size: CGSize(width: 744, height: 1133), regular: true),
        Case(name: "expanded", size: CGSize(width: 1180, height: 820), regular: true),
        Case(name: "large", size: CGSize(width: 1366, height: 1024), regular: true),
        Case(name: "compact-ax-text", size: CGSize(width: 393, height: 852), regular: false, accessibilityText: true),
        Case(name: "compact-sliced", size: CGSize(width: 393, height: 852), regular: false, sliced: true),
        Case(name: "expanded-sliced", size: CGSize(width: 1180, height: 820), regular: true, sliced: true),
    ]

    /// The empty plate, phone and iPad: kept apart from `cases`, which other suites reuse.
    nonisolated static let emptyCases: [Case] = [
        Case(name: "compact-empty", size: CGSize(width: 393, height: 852), regular: false, empty: true),
        Case(name: "expanded-empty", size: CGSize(width: 1180, height: 820), regular: true, empty: true),
    ]

    @Test(arguments: cases + emptyCases)
    func workspace(_ c: Case) async throws {
        let model = WorkspaceModel.test()
        await model.loadProfiles()
        if !c.empty {
            model.addTestCube()
            model.editor.add([ImportedObject(name: "Bracket", mesh: .box(size: [60, 20, 35]))])
        }
        if c.sliced {
            model.startSlice()
            await model.waitForSlice()
        }
        let view = WorkspaceView(model: model, drawsCanvas: false)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await Self.render(view, size: c.size, regular: c.regular)
        try Self.assertSnapshot(image, named: c.name)
    }

    // MARK: Rendering and comparing

    /// Draws `view` in a window of its own and returns the picture once it has settled: after
    /// the layout, sheets and inspector have had `minimum` to land, `ready` holds, and two
    /// small copies of the picture taken 0.15 s apart match. Content that arrives asynchronously
    /// (a log read off the main actor, a tip TipKit makes eligible) can take seconds on a busy
    /// CI runner, so a fixed wait alone gave flaky failures (forge-ios#157). The comparison is
    /// on thumbnails because comparing full pictures in a Debug build made every snapshot
    /// slow (forge-ios#167). The window sets its own appearance and size classes, and
    /// everything it showed is torn down afterwards, so nothing carries over to the next one.
    static func render(_ view: some View, size: CGSize, regular: Bool, dark: Bool = false,
                       minimum: Duration = .seconds(1), timeout: Duration = .seconds(10),
                       until ready: @MainActor () -> Bool = { true }) async throws -> UIImage {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.verticalSizeClass = size.height < 480 ? .compact : .regular
        host.traitOverrides.userInterfaceStyle = dark ? .dark : .light
        window.rootViewController = host
        window.isHidden = false
        defer {
            host.presentedViewController?.dismiss(animated: false)
            window.rootViewController = nil
            window.isHidden = true
        }

        func picture() -> UIImage {
            UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
        }
        try await Task.sleep(for: minimum)
        let deadline = ContinuousClock.now + timeout
        var previous: (small: [UInt8], full: [UInt8]?)?
        while true {
            let image = picture()
            let isReady = ready()
            let small = thumbnail(image)
            var full: [UInt8]?
            // The thumbnail is the quick check; a sheet easing its last point into place barely
            // shows at an eighth of the size, so the full picture confirms. A spinner, a pulsing
            // ring or a blinking caret may still change a little.
            if isReady, let previous, share(differing: previous.small, small) <= 0.01 {
                full = fullPixels(image)
                if let before = previous.full, let full, share(differing: before, full) <= 0.003 { return image }
            }
            // Past the deadline the picture is compared as it is, and its reference decides.
            if ContinuousClock.now >= deadline { return image }
            previous = isReady ? (small, full) : nil
            try await Task.sleep(for: .milliseconds(150))
        }
    }

    /// The picture's pixels at an eighth of its pixel size, for telling whether it still changes.
    static func thumbnail(_ image: UIImage) -> [UInt8] {
        guard let c = image.cgImage else { return [] }
        return pixels(c, width: max(1, c.width / 8), height: max(1, c.height / 8))
    }

    /// The picture's pixels at full size.
    static func fullPixels(_ image: UIImage) -> [UInt8] {
        guard let c = image.cgImage else { return [] }
        return pixels(c, width: c.width, height: c.height)
    }

    /// RGBA bytes of `c` drawn at the given size.
    static func pixels(_ c: CGImage, width: Int, height: Int) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let ctx = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.interpolationQuality = .medium
        ctx?.draw(c, in: CGRect(x: 0, y: 0, width: width, height: height))
        return data
    }

    /// The share of pixels where any colour channel differs by more than 8 of 255. Optimized
    /// even in Debug builds: a full picture has millions of pixels.
    @_optimize(speed)
    static func share(differing a: [UInt8], _ b: [UInt8]) -> Double {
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

    nonisolated static let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Snapshots")

    static func assertSnapshot(_ image: UIImage, named name: String, tolerance: Double = 0.02) throws {
        let png = try #require(image.pngData())
        let reference = directory.appendingPathComponent("\(name).png")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let old = UIImage(contentsOfFile: reference.path) else {
            try png.write(to: reference)
            print("Recorded snapshot \(reference.path)")
            return
        }
        let difference = Self.difference(old, image)
        if difference > tolerance {
            let failed = directory.appendingPathComponent("\(name).failed.png")
            try png.write(to: failed)
            Issue.record("\(name) differs from its reference by \(Int(difference * 100)) % of pixels; see \(failed.lastPathComponent)")
        }
    }

    /// The share of pixels that differ noticeably (any channel by more than 8 of 255).
    static func difference(_ a: UIImage, _ b: UIImage) -> Double {
        guard let ca = a.cgImage, let cb = b.cgImage, ca.width == cb.width, ca.height == cb.height else { return 1 }
        return share(differing: pixels(ca, width: ca.width, height: ca.height), pixels(cb, width: cb.width, height: cb.height))
    }
}
