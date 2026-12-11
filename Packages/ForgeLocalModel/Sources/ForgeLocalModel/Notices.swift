// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What the Licenses screen shows for the on-device model: llama.cpp (MIT, linked into the
/// app) and the model file's own licence, each with its full text.
public struct ThirdPartyNotice: Sendable, Hashable, Identifiable {
    public var name: String
    public var licence: String
    public var source: URL
    public var text: String
    public var id: String { name }

    public static var localModel: [ThirdPartyNotice] {
        let model = LocalModel.forge
        return [
            ThirdPartyNotice(name: "llama.cpp", licence: "MIT", source: URL(string: "https://github.com/ggml-org/llama.cpp")!,
                             text: read("llama.cpp")),
            ThirdPartyNotice(name: "\(model.name) (\(model.author))", licence: model.licence, source: model.source,
                             text: read("Qwen3.5")),
        ]
    }

    private static func read(_ name: String) -> String {
        Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Notices")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }
}
