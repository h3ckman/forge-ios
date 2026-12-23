// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Gallery

/// The snapshot matrix, generated from the registry (`docs/ui/gallery.md`, "The matrix"): every
/// native and kit entry's default variant on iPhone in Light with the System theme and in Dark,
/// and on iPad where its layout branches at the regular width; then each of its other variants
/// and states once, on iPhone in Light with the System theme (on iPad for an iPad-only variant).
/// References are `Snapshots/<entry>--<variant>--<state>--<environment>.png`.
@Suite("Gallery snapshots", .serialized) @MainActor struct GallerySnapshotTests {
    @Test(arguments: SnapshotCase.all)
    func entry(_ snapshot: SnapshotCase) async throws {
        let alert = AlertRun()
        let image = try await Self.draw(snapshot, alert: alert)
        try Snapshot.assert(image, named: snapshot.name)
        let failed = Snapshot.directory(for: #filePath).appendingPathComponent("\(snapshot.name).failed.png")
        if Self.presentingAlert.contains(snapshot.name) && FileManager.default.fileExists(atPath: failed.path) {
            // `until` is first asked once `render`'s own wait for presentations is over, so
            // "found" is when the alert was first looked for, not when it arrived.
            let other = alert.elsewhere.map { "; an alert was in another window, \($0)" } ?? ""
            print("DIAG-345 \(snapshot.name) failed; alert \(alert.found.map { "found after \($0)" } ?? "never shown")\(other); before drawing: \(alert.diagnosis.seen)")
            for (kind, picture) in alert.diagnosis.pictures {
                try picture.pngData()?.write(to: failed.deletingLastPathComponent().appendingPathComponent("\(snapshot.name).\(kind).failed.png"))
            }
        }
    }

    /// Draws one of the matrix's cases. `inspect` sees the window the picture is drawn from, just
    /// before it's drawn; `alert` keeps what an alert case's wait found.
    static func draw(_ snapshot: SnapshotCase, alert: AlertRun = AlertRun(),
                     inspect: (@MainActor (UIWindow) -> Void)? = nil) async throws -> UIImage {
        let entry = try #require(Registry.entry(snapshot.entry))
        let variant = try #require(entry.variants.first { $0.id == snapshot.variant })
        let context = entry.context(variant: variant, state: snapshot.state)
        let environment = snapshot.environment
        let content = entry.view(context).onStage(entry.stage)
            .environment(\.presentsOnAppear, true)
            .environment(\.isGallerySnapshot, true)
            // Our own animations land at once, so a picture never catches a placeholder printing
            // in or rows rising in partway; iOS's own motion is the transaction's, which is off.
            .motionPolicy(speed: 0, reduced: false)
            .environment(\.dynamicTypeSize, environment.textSize)
            .environment(\.workspaceLayout, environment.ipad ? .expanded : .compact)
            .galleryLook(environment.look)
        // An inline entry is drawn the way its stage shows it, with no window around it: the
        // window's safe areas don't apply.
        let view = ZStack {
            Backdrop(entry.backdrop)
            content
        }
        .ignoresSafeArea(entry.stage.isScreen ? [] : .all)

        // Measured without the backdrop, which takes whatever height it's offered.
        let size = Self.size(of: content, for: entry, in: environment)
        // The alert cases wait for their alert in the snapshot's window (h3ckman/forge-ios#345).
        let presentsAlert = Self.presentingAlert.contains(snapshot.name)
        // UIKit animates an alert's arrival whatever SwiftUI's transaction says. Without UIKit's
        // animations the alert and its dimming are in place the frame it's presented, so the
        // picture doesn't depend on how far a runner's render server got through them (#345).
        if presentsAlert { UIView.setAnimationsEnabled(false) }
        defer { if presentsAlert { UIView.setAnimationsEnabled(true) } }
        let started = ContinuousClock.now
        let diagnosis = alert.diagnosis
        let step: @MainActor (UIWindow) async throws -> Void = { window in
            if presentsAlert { try await diagnosis.look(in: window) }
            inspect?(window)
        }
        // 1×: the matrix is hundreds of pictures, and a moved control still shows at that scale.
        return try await Snapshot.render(view, size: size, regular: environment.ipad, dark: environment.dark,
                                         increasedContrast: environment.increasedContrast,
                                         tint: environment.look.tint.map(UIColor.init), scale: 1,
                                         timeout: .seconds(15), until: { window in
            guard presentsAlert else { return true }
            if alert.found == nil && Self.alertIsShown(in: window) { alert.found = ContinuousClock.now - started }
            if alert.found == nil, alert.elsewhere == nil { alert.elsewhere = Self.windowShowingAlert(besides: window) }
            return alert.found != nil
        }, then: presentsAlert || inspect != nil ? step : nil)
    }

    /// Cases iOS draws one of two ways from run to run, left out of the matrix until they settle;
    /// their references stay, as the picture a person sees.
    /// - The toolbar's confirmation dialog lands at the top left in about half the runs, and no
    ///   wait moves it beside its button (h3ckman/forge-ios#444).
    nonisolated static let unsettled: Set<String> = ["native.confirmation-dialogs--toolbar--full--iphone-light-system"]

    /// What an alert case's wait found: when the alert was first seen, another window that held
    /// one, and what the window held just before drawing (h3ckman/forge-ios#345).
    @MainActor final class AlertRun {
        var found: Duration?
        var elsewhere: String?
        let diagnosis = AlertDiagnosis()
    }

    /// Every controller presented in `window`, outermost first.
    static func presented(in window: UIWindow) -> [UIViewController] {
        var shown: [UIViewController] = []
        var next = window.rootViewController?.presentedViewController
        while let controller = next {
            shown.append(controller)
            next = controller.presentedViewController
        }
        return shown
    }

    /// Whether the last controller presented in `window` sits in its bottom quarter, beside a
    /// bottom toolbar's button, rather than at the top where a dialog waits before it's anchored.
    static func dialogIsAtTheBottom(in window: UIWindow) -> Bool {
        guard let dialog = presented(in: window).last, let view = dialog.view, view.window === window else { return false }
        let frame = view.convert(view.bounds, to: window)
        return frame.maxY > window.bounds.height * 0.75
    }

    /// What an alert case's window held just before its picture was drawn, for its DIAG-345 line,
    /// and the same moment drawn three other ways, kept beside a failed picture: the alert's
    /// container alone, the alert alone, and the window's `snapshotView` in a window of its own.
    @MainActor final class AlertDiagnosis {
        var seen = "not reached"
        var pictures: [(String, UIImage)] = []

        /// The alert's opacity (as set, then as on screen), its container's, the animations still
        /// running in the window, whether the window draws completely, and the three pictures.
        func look(in window: UIWindow) async throws {
            var next = window.rootViewController?.presentedViewController
            while let shown = next, !(shown is UIAlertController) { next = shown.presentedViewController }
            guard let alert = next, let container = alert.view.superview else { seen = "no alert in the window"; return }
            func opacity(_ view: UIView) -> String { "\(view.layer.opacity)/\(view.layer.presentation()?.opacity ?? -1)" }
            func animations(_ layer: CALayer) -> [String] {
                let own = (layer.animationKeys() ?? []).filter { layer.animation(forKey: $0)?.duration.isFinite == true }
                return own.map { "\(type(of: layer)).\($0)" } + (layer.sublayers ?? []).flatMap(animations)
            }
            let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
            format.scale = 1
            func drawn(_ view: UIView) -> (UIImage, Bool) {
                var complete = false
                let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
                    complete = view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
                }
                return (image, complete)
            }
            let (_, complete) = drawn(window)
            pictures = [("container", drawn(container).0), ("alert", drawn(alert.view).0)]
            if let scene = window.windowScene, let copy = window.snapshotView(afterScreenUpdates: true) {
                let holder = UIWindow(windowScene: scene)
                holder.frame = window.frame
                holder.addSubview(copy)
                holder.isHidden = false
                try await Snapshot.frames(2)
                pictures.append(("snapshot-view", drawn(holder).0))
                holder.isHidden = true
            }
            seen = "alert opacity \(opacity(alert.view)), container \(opacity(container)), "
                + "finite animations \(animations(window.layer).prefix(8)), drawn completely \(complete)"
        }
    }

    /// The cases whose entry presents an alert on appear.
    nonisolated static let presentingAlert: Set<String> = [
        "native.alerts--two--full--iphone-light-system", "native.alerts--two--full--iphone-dark",
        "native.alerts--one--full--iphone-light-system", "native.alerts--destructive--full--iphone-light-system",
        "native.alerts--text-field--full--iphone-light-system", "native.alerts--error--full--iphone-light-system",
        "native.alerts--three--full--iphone-light-system", "kit.delete-account--confirm--full--iphone-light-system",
        "kit.delete-account--confirm--full--iphone-dark", "kit.delete-account--confirm--error--iphone-light-system",
    ]

    /// Whether `window`, the one the picture is drawn from, presents an alert.
    private static func alertIsShown(in window: UIWindow) -> Bool {
        var next = window.rootViewController?.presentedViewController
        while let shown = next {
            if shown is UIAlertController { return true }
            next = shown.presentedViewController
        }
        return false
    }

    /// Another window on the app's scenes that presents an alert, described for the DIAG line.
    private static func windowShowingAlert(besides window: UIWindow) -> String? {
        let other = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            .first { $0 !== window && alertIsShown(in: $0) }
        return other.map { "\(type(of: $0)), key \($0.isKeyWindow), hidden \($0.isHidden), root \($0.rootViewController.map { "\(type(of: $0))" } ?? "none")" }
    }

    /// A whole-screen entry gets the device's window; anything else its stage: the window's
    /// width (a form or list fills it edge to edge on iPhone, as on the stage), as tall as it
    /// wants to be, at least its minimum, unless it takes all the height it's offered (a list
    /// or form), when it gets a little more than its minimum.
    static func size(of view: some View, for entry: GalleryEntry, in environment: SnapshotEnvironment) -> CGSize {
        guard let minimum = entry.stage.minHeight else {
            return environment.ipad ? Snapshot.Layout.expanded.size : Snapshot.Layout.compact.size
        }
        let width = environment.ipad ? Snapshot.Layout.medium.size.width : Snapshot.Layout.compact.size.width
        let offered = 3000.0
        let fitted = UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: offered)).height
        let floor = environment.textSize.isAccessibilitySize ? minimum * 1.6 : minimum
        let height = fitted >= offered - 1 ? floor : max(floor, fitted.rounded(.up))
        return CGSize(width: width, height: min(height, Snapshot.Layout.compact.size.height * 1.5))
    }
}

/// Every reference is a picture the matrix draws: a reference left behind by a removed entry,
/// variant or state, or by a trim of the matrix, fails here instead of sitting in the repo. A
/// suite of its own, so the `Unit` plan, which skips the matrix, still runs it.
@Suite("Gallery snapshot references") @MainActor struct GallerySnapshotReferenceTests {
    @Test func everyReferenceIsDrawn() throws {
        let drawn = Set(SnapshotCase.matrix().map { "\($0.name).png" })
        let references = try FileManager.default.contentsOfDirectory(atPath: Snapshot.directory(for: #filePath).path)
            .filter { $0.hasSuffix(".png") && !$0.hasSuffix(".failed.png") }
        let orphans = references.filter { !drawn.contains($0) }.sorted()
        #expect(orphans.isEmpty, "references no case draws: \(orphans.joined(separator: ", "))")
    }
}

/// One of the matrix's environments.
struct SnapshotEnvironment: Sendable {
    let name: String
    var ipad = false
    var dark = false
    var thingforge = true
    var textSize = DynamicTypeSize.large
    var increasedContrast = false

    static let iPhoneLightSystem = SnapshotEnvironment(name: "iphone-light-system", thingforge: false)
    static let iPhoneDark = SnapshotEnvironment(name: "iphone-dark", dark: true)
    static let iPadLight = SnapshotEnvironment(name: "ipad-light", ipad: true)

    /// The committed matrix's environments, in matrix order.
    static let committed: [SnapshotEnvironment] = [.iPhoneLightSystem, .iPhoneDark, .iPadLight]

    var platform: Platform { ipad ? .iPad : .iPhone }
    /// The theme's look: its tint reaches SwiftUI with `.galleryLook(_:)` and what UIKit draws
    /// (an alert's preferred action) through the window's tint, as `.appAppearance(_:)` does live.
    var look: GalleryLook { thingforge ? .app : GalleryLook(theme: .system) }
}

/// One picture in the matrix.
struct SnapshotCase: CustomTestStringConvertible, Sendable {
    let entry: String
    let variant: String
    let state: EntryState
    let environment: SnapshotEnvironment

    var name: String { "\(entry)--\(variant)--\(state.rawValue)--\(environment.name)" }
    var testDescription: String { name }

    /// The cases a run draws: the whole matrix, or with `GALLERY_SNAPSHOT_ONLY` (entry ids,
    /// comma-separated; the Gallery test plan passes the build setting of that name, and an empty
    /// one means the whole matrix) only those entries' cases, in matrix order. On CI (`CI=true`,
    /// which the Forge test plan passes) the alert cases are left out: CI's runner draws the page
    /// without the alert, and they run on a Mac instead (h3ckman/forge-ios#435). The unsettled
    /// cases are left out everywhere (`GallerySnapshotTests.unsettled`).
    static var all: [SnapshotCase] {
        let environment = ProcessInfo.processInfo.environment
        let ids = environment["GALLERY_SNAPSHOT_ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
        let only = ids?.isEmpty == false ? ids : nil
        let onCI = environment["CI"] == "true"
        return matrix().filter {
            (only?.contains($0.entry) ?? true) && !(onCI && GallerySnapshotTests.presentingAlert.contains($0.name))
                && !GallerySnapshotTests.unsettled.contains($0.name)
        }
    }

    /// Every case, from the registry: the default variant and state on iPhone in Light with the
    /// System theme and in Dark, and on iPad when the entry branches at the regular width or isn't
    /// on iPhone; then every other variant and state once, in the first of those environments
    /// the variant runs in.
    static func matrix() -> [SnapshotCase] {
        Registry.snapshotted.flatMap { entry -> [SnapshotCase] in
            let runs = { (variant: Variant) in
                SnapshotEnvironment.committed.filter {
                    entry.platforms.contains($0.platform) && variant.platforms.contains($0.platform)
                }
            }
            let platforms = runs(entry.defaultVariant)
            let onIPhone = platforms.contains { $0.platform == .iPhone }
            let main = platforms.filter { !$0.ipad || entry.branchesAtRegularWidth || !onIPhone }.map {
                SnapshotCase(entry: entry.id, variant: entry.defaultVariant.id, state: entry.defaultState, environment: $0)
            }
            let first = platforms.first ?? .iPadLight
            let variants = entry.variants.dropFirst().filter(\.snapshotted).map {
                SnapshotCase(entry: entry.id, variant: $0.id, state: entry.defaultState, environment: runs($0).first ?? first)
            }
            let states = entry.states(for: entry.defaultVariant).dropFirst().map {
                SnapshotCase(entry: entry.id, variant: entry.defaultVariant.id, state: $0, environment: first)
            }
            return main + variants + states
        }
    }
}
