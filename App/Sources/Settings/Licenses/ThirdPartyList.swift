// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The app's checked license list, `third-party.json` at the repo's root, bundled with the app
/// (forge D-73; its schema is forge's `spec/third-party.schema.json`).
struct ThirdPartyList: Decodable, Sendable {
    static let supportedVersion = 1

    enum Use: String, Decodable { case shipped, downloaded, build, test, ci }

    /// A third-party thing this repo uses.
    struct Component: Decodable, Identifiable, Sendable {
        let id: String
        let name: String
        let version: String
        /// An SPDX license expression.
        let license: String
        let use: Use
        /// The repo path of its license text.
        let licenseFile: String?
        let source: URL

        /// It's part of the llama.cpp the app links: its version is llama.cpp's repo at a commit.
        var isInsideLlama: Bool { version.hasPrefix("ggml-org/llama.cpp@") }
    }

    /// One of our own packages, by its identity in `Package.resolved`, at the version it's pinned at.
    struct Include: Decodable, Sendable {
        let name: String
        let version: String
        /// The repo path of the `Package.resolved` that pins it.
        let pin: String
        /// Its own list at that version or, for a version older than the lists, its notice.
        let list: URL?
        let notice: URL?
    }

    let components: [Component]
    let includes: [Include]
}

extension ThirdPartyList {
    init(data: Data) throws {
        struct Format: Decodable { let version: Int }
        let decoder = JSONDecoder()
        let version = try decoder.decode(Format.self, from: data).version
        guard version == Self.supportedVersion else { throw LicenseError.unknownListVersion(version) }
        self = try decoder.decode(Self.self, from: data)
    }

    /// The list the app carries.
    static func bundled() throws -> ThirdPartyList {
        guard let url = Bundle.main.url(forResource: "third-party", withExtension: "json") else {
            throw LicenseError.missingText("third-party.json")
        }
        return try ThirdPartyList(data: Data(contentsOf: url))
    }
}
