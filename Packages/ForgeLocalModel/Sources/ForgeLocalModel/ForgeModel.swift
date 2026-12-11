// SPDX-License-Identifier: MPL-2.0
import Foundation

extension LocalModel {
    /// Forge's model for every supported device (forge D-51), picked on the eval sets: see
    /// `docs/reports/ai/local-model-comparison.md`. Qwen3.5 4B, the family's larger size,
    /// scored no better there at twice the memory, so there's no large pack. Changing a
    /// model is a new pack: new id, file, checksum and eval report.
    public static let forge = LocalModel(
        id: "forge-model-1",
        name: "Qwen3.5 2B",
        author: "Qwen team, Alibaba Cloud",
        licence: "Apache-2.0",
        source: URL(string: "https://huggingface.co/Qwen/Qwen3.5-2B")!,
        fileName: "Qwen3.5-2B-Q4_K_M.gguf",
        byteCount: 1_280_835_840,
        sha256: "aaf42c8b7c3cab2bf3d69c355048d4a0ee9973d48f16c731c0520ee914699223",
        download: URL(string: "https://github.com/h3ckman/forge-ios/releases/download/forge-model-1/Qwen3.5-2B-Q4_K_M.gguf")!,
        assetPackID: "forge-model-1",
        contextTokens: 4096,
        // 442 MB of footprint above the app's on a Mac, with the 1.2 GB of weights mapped from
        // the file on top (clean pages the system can drop); rounded up to leave room for
        // Metal's buffers on iOS (docs/reports/ai/local-model-comparison.md).
        footprintBytes: 1_024 << 20,
        minimumPhysicalMemory: 3_584 << 20,
        prompt: .init(assistantPrefix: "<think>\n\n</think>\n\n")
    )
}
