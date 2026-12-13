// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ModelViewer
@testable import Forge

/// The Workspace at every layout class (forge docs/ui-design.md, "Testing all sizes"), drawn
/// with `Snapshot`. The 3D canvas is a placeholder (RealityKit doesn't draw offscreen).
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
        let image = try await Snapshot.render(view, size: c.size, regular: c.regular)
        try Snapshot.assert(image, named: c.name)
    }
}
