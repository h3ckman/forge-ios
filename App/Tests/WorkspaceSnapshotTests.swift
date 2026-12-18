// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ModelViewer
@testable import Forge

/// The Workspace (forge docs/ui-design.md, "Testing all sizes"; `docs/ui/snapshot-tests.md`): the
/// plate at each class it arranges differently (compact height puts panels beside the canvas,
/// medium hides the navigator), sliced, and empty. The 3D canvas is a placeholder (RealityKit
/// doesn't draw offscreen). References are `Snapshots/workspace-*.png`.
@Suite("Workspace snapshots", .serialized) @MainActor struct WorkspaceSnapshotTests {
    private func snapshot(_ name: String, _ layout: Snapshot.Layout, sliced: Bool = false, empty: Bool = false) async throws {
        let model = WorkspaceModel.test()
        await model.loadProfiles()
        if !empty {
            model.addTestCube()
            model.editor.add([ImportedObject(name: "Bracket", mesh: .box(size: [60, 20, 35]))])
        }
        if sliced {
            model.startSlice()
            await model.waitForSlice()
        }
        let image = try await AppSnapshot.render(WorkspaceView(model: model, drawsCanvas: false), in: layout)
        try Snapshot.assert(image, named: "\(name)-\(layout.name)")
    }

    @Test(arguments: Snapshot.Layout.screen + [.compactHeight, .medium])
    func plate(_ layout: Snapshot.Layout) async throws {
        try await snapshot("workspace", layout)
    }

    @Test(arguments: [Snapshot.Layout.compact, .expanded])
    func sliced(_ layout: Snapshot.Layout) async throws {
        try await snapshot("workspace-sliced", layout, sliced: true)
    }

    @Test(arguments: [Snapshot.Layout.compact, .expanded])
    func empty(_ layout: Snapshot.Layout) async throws {
        try await snapshot("workspace-empty", layout, empty: true)
    }
}
