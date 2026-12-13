// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge

/// Part's object-in-focus layer (docs/plans/create-camera.md, E2) over a synthetic frame, at
/// every layout class (forge D-25) and with accessibility text. References live in
/// `Snapshots/depth-overlay-*.png`; rendering and comparing as in `WorkspaceSnapshotTests`.
@Suite("Depth overlay snapshots", .serialized) @MainActor struct DepthOverlaySnapshotTests {
    nonisolated static let cases = WorkspaceSnapshotTests.cases.filter { !$0.sliced }

    @Test(arguments: cases)
    func objectInFocus(_ c: WorkspaceSnapshotTests.Case) async throws {
        let view = DepthOverlayPreviewHost(landscape: c.size.width > c.size.height)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular, dark: true)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "depth-overlay-\(c.name)")
    }

    /// From the box's side: the hidden edges move, the size stays.
    @Test func fromTheSide() async throws {
        let view = DepthOverlayPreviewHost(angle: 1.4)
        let image = try await WorkspaceSnapshotTests.render(view, size: CreateSnapshotTests.phone, regular: false, dark: true)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "depth-overlay-side")
    }

    /// Full screen: the box and its size, without *Use*.
    @Test func fullScreen() async throws {
        let view = DepthOverlayPreviewHost(showsUse: false)
        let image = try await WorkspaceSnapshotTests.render(view, size: CreateSnapshotTests.phone, regular: false, dark: true)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "depth-overlay-full-screen")
    }
}
