// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// A row pinned under the title (ForgeUI's `stickyBar`) goes down with a page that's pulled past
/// its top, as pull to refresh does, so the title and search field never slide over it
/// (h3ckman/forge-ios#412). `PinnedBarUITests` covers the other way, a drag up.
@Suite("A pinned row follows a pull", .serialized) @MainActor
struct PinnedBarTests {
    @Test func thePinnedRowGoesDownWithThePage() async throws {
        let frames = PinnedFrames()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: PinnedPage(frames: frames))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Snapshot.frames(5)
        let barAtRest = try #require(frames.bar), pageAtRest = try #require(frames.page)

        let scroll = try #require(Self.scrollView(in: window))
        scroll.contentOffset.y = -scroll.adjustedContentInset.top - 100
        try await Snapshot.frames(5)

        let bar = try #require(frames.bar), page = try #require(frames.page)
        #expect(abs(page - pageAtRest - 100) <= 1, "the page went down \(page - pageAtRest)")
        #expect(abs(bar - barAtRest - 100) <= 1, "the pinned row went down \(bar - barAtRest)")
    }

    private static func scrollView(in view: UIView) -> UIScrollView? {
        (view as? UIScrollView) ?? view.subviews.lazy.compactMap(scrollView(in:)).first
    }
}

@Observable @MainActor private final class PinnedFrames {
    var bar: CGFloat?
    var page: CGFloat?
}

private struct PinnedPage: View {
    let frames: PinnedFrames

    var body: some View {
        NavigationStack {
            ScrollView {
                Color.gray.frame(height: 2000)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { frames.page = $0 }
            }
            .stickyBar {
                Text(verbatim: "All")
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { frames.bar = $0 }
            }
            .navigationTitle(Text(verbatim: "Library"))
        }
    }
}
