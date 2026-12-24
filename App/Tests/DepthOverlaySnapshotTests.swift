// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Part's object-in-focus layer (docs/plans/create-camera.md, E2) over a synthetic frame, at a
/// screen's layouts plus compact height, where it lies on its side (`docs/ui/snapshot-tests.md`).
/// References live in `Snapshots/depth-overlay-*.png`.
@Suite("Depth overlay snapshots", .serialized) @MainActor struct DepthOverlaySnapshotTests {
    @Test(arguments: Snapshot.Layout.screen + [.compactHeight])
    func objectInFocus(_ c: Snapshot.Layout) async throws {
        var layout = c
        layout.dark = true
        let view = DepthOverlayPreviewHost(landscape: c.size.width > c.size.height)
        let image = try await AppSnapshot.render(view, in: layout)
        try AppSnapshot.assert(image, named: "depth-overlay-\(c.name)")
    }

    /// From the box's side: the hidden edges move, the size stays.
    @Test func fromTheSide() async throws {
        let view = DepthOverlayPreviewHost(angle: 1.4)
        let image = try await AppSnapshot.render(view, size: Snapshot.Layout.compact.size, regular: false, dark: true)
        try AppSnapshot.assert(image, named: "depth-overlay-side")
    }

    /// Full screen: the box and its size, without *Use*.
    @Test func fullScreen() async throws {
        let view = DepthOverlayPreviewHost(showsUse: false)
        let image = try await AppSnapshot.render(view, size: Snapshot.Layout.compact.size, regular: false, dark: true)
        try AppSnapshot.assert(image, named: "depth-overlay-full-screen")
    }
}
