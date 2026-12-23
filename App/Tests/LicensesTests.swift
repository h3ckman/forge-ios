// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import Forge

/// Settings › Licenses links OrcaSlicer's notice and SlicerKit's license at the SlicerKit release
/// the app pins (forge-ios#418). The pin lives in `Package.resolved`; this fails when it moves
/// and `SlicerKitRelease.version` doesn't.
@Suite("Licenses") struct LicensesTests {
    private struct Resolved: Decodable {
        struct Pin: Decodable {
            struct State: Decodable { let version: String? }
            let identity: String
            let state: State
        }
        let pins: [Pin]
    }

    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func linksTheSlicerKitReleaseThePinNames() throws {
        let url = Self.root.appending(path: "Forge.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved")
        let resolved = try JSONDecoder().decode(Resolved.self, from: Data(contentsOf: url))
        let pin = try #require(resolved.pins.first { $0.identity == "slicerkit" }, "no SlicerKit pin in \(url.path)")
        #expect(pin.state.version == SlicerKitRelease.version,
                "SlicerKit is pinned at \(pin.state.version ?? "no version"): move SlicerKitRelease.version with it")
        #expect(SlicerKitRelease.orcaNotice.absoluteString
                == "https://github.com/h3ckman/SlicerKit/blob/\(SlicerKitRelease.version)/engines/orca/NOTICE.md")
    }
}
