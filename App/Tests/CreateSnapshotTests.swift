// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ProjectFormat
@testable import Forge

/// The Create tab at every layout class (forge D-25), with the camera placeholder (there's
/// no camera in the Simulator) and a capture part-way through. References live in
/// `Snapshots/create-*.png`; rendering and comparing as in `WorkspaceSnapshotTests`.
@Suite("Create snapshots", .serialized) @MainActor struct CreateSnapshotTests {
    @Test(arguments: WorkspaceSnapshotTests.cases)
    func create(_ c: WorkspaceSnapshotTests.Case) async throws {
        let view = CreatePreviewHost()
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "create-\(c.name)")
    }

    /// On a phone the details open as a sheet over the camera.
    @Test func detailsOnAPhone() async throws {
        let view = CreatePreviewHost(showsDetails: true)
        let image = try await WorkspaceSnapshotTests.render(view, size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "create-compact-details")
    }

    @Test func emptyWithStarters() async throws {
        let view = CreatePreviewHost(session: CaptureSession())
        let image = try await WorkspaceSnapshotTests.render(view, size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "create-compact-empty")
    }

    /// Each mode's card and capture bar on a phone.
    @Test(arguments: CaptureMode.allCases)
    func modes(_ mode: CaptureMode) async throws {
        let view = CreatePreviewHost(mode: mode)
        let image = try await WorkspaceSnapshotTests.render(view, size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "create-mode-\(mode.rawValue)")
    }
}
