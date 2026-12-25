// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The license texts of what this package brings into an app: llama.cpp, which it links, and the
/// model file it downloads. An app that uses the package has to pass them on.
public enum LocalModelNotices {
    /// There's no text for that id, or it isn't in the app's bundle.
    public struct MissingText: LocalizedError, Equatable {
        public let id: String

        public init(id: String) { self.id = id }

        public var errorDescription: String? { "ForgeLocalModel has no license text for \(id)." }
    }

    /// The full license text of one of them, by its id in the app's `third-party.json`:
    /// `llama-cpp` or `qwen3-5-2b`.
    public static func text(for id: String) throws -> String {
        guard let url = Bundle.module.url(forResource: id, withExtension: "txt", subdirectory: "Notices") else {
            throw MissingText(id: id)
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
