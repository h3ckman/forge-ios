// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
@testable import Gallery

/// The floating control over a running scene, in its four states, over a photo so its glass
/// shows: closed, open, faded while the scene is used, and faded with VoiceOver on, when it
/// stays shown. References are in `Snapshots/` beside this file, apart from the matrix's.
@Suite("Runner control snapshots", .serialized) @MainActor struct RunnerControlSnapshotTests {
    enum Look: String, CaseIterable, Sendable {
        case collapsed, expanded, faded, fadedVoiceOver = "faded-voiceover"
    }

    @Test(arguments: Look.allCases)
    func control(_ look: Look) async throws {
        let view = ZStack {
            Backdrop(.photo).ignoresSafeArea()
            RunnerControl(name: "Library", close: {}, tune: {}, startsExpanded: look == .expanded,
                          startsFaded: look == .faded || look == .fadedVoiceOver,
                          assistiveTechnology: look == .fadedVoiceOver)
        }
        .environment(\.isGallerySnapshot, true)
        .motionPolicy(speed: 0, reduced: false)
        let image = try await Snapshot.render(view, in: .compact)
        try Snapshot.assert(image, named: "runner-control--\(look.rawValue)")
    }
}
