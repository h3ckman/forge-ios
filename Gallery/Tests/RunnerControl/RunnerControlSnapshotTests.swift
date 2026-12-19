// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import Testing
@testable import Gallery

/// The floating control over a running scene, closed, over a photo so its glass shows: in each
/// corner, faded while the scene is used, faded with VoiceOver on (when it stays shown), and at
/// the largest text size. Its open menu is the system's and has no picture: a menu appears
/// after the first frame. References are in `Snapshots/` beside this file, apart from the
/// matrix's.
@Suite("Runner control snapshots", .serialized) @MainActor struct RunnerControlSnapshotTests {
    enum Look: String, CaseIterable, Sendable {
        case topTrailing = "top-trailing", topLeading = "top-leading"
        case bottomLeading = "bottom-leading", bottomTrailing = "bottom-trailing"
        case faded, fadedVoiceOver = "faded-voiceover", largestText = "ax5"

        var corner: RunnerCorner {
            switch self {
            case .topLeading: .topLeading
            case .bottomLeading: .bottomLeading
            case .bottomTrailing: .bottomTrailing
            default: .topTrailing
            }
        }
    }

    @Test(arguments: Look.allCases)
    func control(_ look: Look) async throws {
        let view = ZStack {
            Backdrop(.photo).ignoresSafeArea()
            RunnerControl(name: "Library", close: {}, tune: {}, pinnedCorner: look.corner,
                          startsFaded: look == .faded || look == .fadedVoiceOver,
                          assistiveTechnology: look == .fadedVoiceOver)
        }
        .environment(\.dynamicTypeSize, look == .largestText ? .accessibility5 : .large)
        .environment(\.isGallerySnapshot, true)
        .motionPolicy(speed: 0, reduced: false)
        let image = try await Snapshot.render(view, in: .compact)
        try Snapshot.assert(image, named: "runner-control--\(look.rawValue)")
    }
}
