// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The model file Forge runs on device, as one versioned pack (forge D-51: one bundled model
/// at most, picked by evals, updated as a whole). The same GGUF file is meant for Android.
public struct LocalModel: Sendable, Hashable, Codable, Identifiable {
    /// The pack: `forge-model-<n>`. A new model or quantization is a new pack version.
    public var id: String
    /// The model as people know it, in AI labels: "Qwen3.5 2B".
    public var name: String
    /// Who made it, for the Licenses screen.
    public var author: String
    public var licence: String
    /// The model card, for the Licenses screen.
    public var source: URL
    public var fileName: String
    public var byteCount: Int64
    /// SHA-256 of the file, lowercase hex: checked after every download and before first use.
    public var sha256: String
    /// Our own GitHub release asset: the fallback when Apple-hosted asset packs aren't available (D-24).
    public var download: URL
    /// The Background Assets pack id when Apple hosts it.
    public var assetPackID: String
    /// The context the runtime opens: enough for every instruction set the model runs.
    public var contextTokens: Int
    /// Footprint measured with `contextTokens` loaded and a reply generated (weights, KV
    /// cache, compute buffers); the memory check adds headroom on top.
    public var footprintBytes: Int64
    /// Model-specific prompt details the chat template doesn't cover.
    public var prompt: PromptFormat

    public struct PromptFormat: Sendable, Hashable, Codable {
        /// Text after the template's assistant header: Qwen3.5 gets an empty think block so
        /// it answers without reasoning first.
        public var assistantPrefix: String
        /// Added to the end of the system message: SmolLM3's `/no_think`.
        public var systemSuffix: String

        public init(assistantPrefix: String = "", systemSuffix: String = "") {
            self.assistantPrefix = assistantPrefix
            self.systemSuffix = systemSuffix
        }
    }

    public init(id: String, name: String, author: String, licence: String, source: URL, fileName: String, byteCount: Int64,
                sha256: String, download: URL, assetPackID: String, contextTokens: Int, footprintBytes: Int64,
                prompt: PromptFormat = PromptFormat()) {
        self.id = id
        self.name = name
        self.author = author
        self.licence = licence
        self.source = source
        self.fileName = fileName
        self.byteCount = byteCount
        self.sha256 = sha256
        self.download = download
        self.assetPackID = assetPackID
        self.contextTokens = contextTokens
        self.footprintBytes = footprintBytes
        self.prompt = prompt
    }
}
