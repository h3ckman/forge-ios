// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Gallery

/// Every entry's every variant and state draws under both themes without crashing. There are no
/// pictures to compare: each case lays the entry out in a window for a few frames, so the whole
/// registry runs in a couple of minutes. A tint that resolves through itself (`.tint(.tint)`)
/// overflows the stack only under a theme that sets one, and the snapshot matrix draws most
/// variants under the System theme alone (h3ckman/forge-ios#289).
@Suite("Gallery renders", .serialized) @MainActor struct GalleryRenderTests {
    @Test(arguments: RenderCase.all)
    func entry(_ render: RenderCase) async throws {
        try await Self.draw(render)
    }

    /// The variants that crashed under Thingforge, named so a filtered run still covers them.
    @Test(arguments: RenderCase.crashedUnderThingforge)
    func crashedUnderThingforge(_ render: RenderCase) async throws {
        try await Self.draw(render)
    }

    /// Every entry's snippet as its About section shows it, right to left. A sideways scroll view
    /// of code with an empty line gets a NaN offset in a right-to-left layout, and UIKit stops the
    /// app for it, so `CodeBlock` lays code out left to right (h3ckman/forge-ios#260).
    @Test func snippetsRightToLeft() async throws {
        let snippets = Registry.all.map(\.snippet).filter { !$0.isEmpty }
        #expect(snippets.contains { $0.contains("\n\n") })
        for snippet in snippets {
            try await Self.show(
                ScrollView {
                    CodeBlock(snippet, copyTitle: Text(verbatim: "Copy"), copiedTitle: Text(verbatim: "Copied"))
                }
                .environment(\.layoutDirection, .rightToLeft)
            )
        }
    }

    private static func draw(_ render: RenderCase) async throws {
        let entry = try #require(Registry.entry(render.entry))
        let variant = try #require(entry.variants.first { $0.id == render.variant })
        let view = entry.view(entry.context(variant: variant, state: render.state)).onStage(entry.stage)
            .environment(\.presentsOnAppear, true)
            .environment(\.isGallerySnapshot, true)
            .motionPolicy(speed: 0, reduced: false)
            .galleryLook(render.theme.look)
        try await show(view)
    }

    /// Lays `view` out in a window of its own for a few frames.
    private static func show(_ view: some View) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: Snapshot.Layout.compact.size)
        let host = UIHostingController(rootView: view)
        // A presentation an earlier case left behind goes first, as in `Snapshot.render`.
        for leftover in scene.windows where leftover !== window {
            if let root = leftover.rootViewController { try await Snapshot.dismissPresentations(from: root) }
        }
        window.rootViewController = host
        window.isHidden = false
        defer {
            window.rootViewController = nil
            window.isHidden = true
        }
        host.view.layoutIfNeeded()
        // Presentations asked for on appear arrive a frame or two later; their content draws too.
        try await Snapshot.frames(4)
        // Waits for one still arriving to leave, which `dismiss(animated: false)` alone doesn't.
        try await Snapshot.dismissPresentations(from: host)
    }
}

/// One entry, variant and state under one theme.
struct RenderCase: CustomTestStringConvertible, Sendable {
    enum Theme: String, CaseIterable, Sendable {
        case thingforge, system

        @MainActor var look: GalleryLook { self == .thingforge ? .app : GalleryLook(theme: .system) }
    }

    let entry: String
    let variant: String
    let state: EntryState
    let theme: Theme

    var testDescription: String { "\(entry)--\(variant)--\(state.rawValue)--\(theme.rawValue)" }

    /// Every entry, including scenes: each variant in its default state, each other state in the
    /// first variant that shows it (`states(for:)`), under each theme.
    static var all: [RenderCase] {
        Registry.all.flatMap { entry -> [RenderCase] in
            let variants = entry.variants.map { (variant: $0.id, state: entry.defaultState) }
            let states = entry.states.dropFirst().compactMap { state in
                entry.variants.first { entry.states(for: $0).contains(state) }.map { (variant: $0.id, state: state) }
            }
            return (variants + states).flatMap { pair in
                Theme.allCases.map { RenderCase(entry: entry.id, variant: pair.variant, state: pair.state, theme: $0) }
            }
        }
    }

    static var crashedUnderThingforge: [RenderCase] {
        [("kit.capsule-label", "in-use"), ("kit.capture-focus-exposure", "subject"), ("kit.capture-badges", "feed")]
            .flatMap { entry, variant in
                Theme.allCases.map { RenderCase(entry: entry, variant: variant, state: .full, theme: $0) }
            }
    }
}
