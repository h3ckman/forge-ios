// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Where the source this build was made from is (docs/store/compliance.md): the tag for a TestFlight
/// or App Store build, and the repo for any other, which has no tag of its own.
struct BuildSource: Sendable {
    private static let repo = URL(string: "https://github.com/h3ckman/forge-ios")!

    /// The release's tag, "ios-v0.1.0"; nil in a development build.
    let tag: String?

    /// - Parameter tag: `FORGE_SOURCE_TAG`, which only the TestFlight job sets (`apple.yml`); it's
    ///   empty in every other build.
    init(tag: String?) { self.tag = tag.flatMap { $0.isEmpty ? nil : $0 } }

    static let current = BuildSource(tag: Bundle.main.object(forInfoDictionaryKey: "ForgeSourceTag") as? String)

    var url: URL { tag.map { Self.repo.appending(path: "tree/\($0)") } ?? Self.repo }

    /// What the license pages show as the app's version.
    var version: String { tag ?? String(localized: "Development build", comment: "Settings: a build with no release tag") }
}
