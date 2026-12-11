// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation

public enum LocalModelError: Error, Sendable, Equatable, CustomStringConvertible {
    case notDownloaded
    case checksumMismatch
    case notEnoughMemory(neededBytes: Int64, availableBytes: Int64)
    case unsupportedDevice(String)
    case loadFailed
    case grammar
    case decode(Int32)

    public var description: String {
        switch self {
        case .notDownloaded: "The model isn't downloaded"
        case .checksumMismatch: "The downloaded model is damaged; download it again"
        case .notEnoughMemory(let needed, let available):
            "Not enough free memory for the model (needs \(ByteCountFormatter.string(fromByteCount: needed, countStyle: .memory)), \(ByteCountFormatter.string(fromByteCount: available, countStyle: .memory)) free)"
        case .unsupportedDevice(let why): why
        case .loadFailed: "The model couldn't be loaded"
        case .grammar: "The output format couldn't be turned into a grammar"
        case .decode(let code): "The model stopped with error \(code)"
        }
    }
}

/// Timings of one `complete` call, for eval reports and the speed shown in Settings.
public struct LocalRunStats: Sendable, Hashable, Codable {
    public var promptTokens = 0
    /// Prompt tokens already in the context from an earlier call, not decoded again.
    public var reusedTokens = 0
    public var promptSeconds = 0.0
    public var generatedTokens = 0
    public var generateSeconds = 0.0

    public var promptTokensPerSecond: Double { promptSeconds > 0 ? Double(promptTokens - reusedTokens) / promptSeconds : 0 }
    public var generatedTokensPerSecond: Double { generateSeconds > 0 ? Double(generatedTokens) / generateSeconds : 0 }

    public init() {}
}

#if canImport(llama)
import llama

/// The loaded model and its context, on a serial queue of its own so inference never runs on
/// the main thread or ties up the cooperative pool. One request at a time (the actor queues
/// the rest); the context is kept between calls, so the shared beginning of a prompt (the
/// instructions, earlier tool rounds) isn't decoded again.
public actor LlamaRuntime: ConstrainedTextModel {
    private let queue = DispatchSerialQueue(label: "forge.local-model", qos: .userInitiated)
    public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    public nonisolated let model: LocalModel
    private let handles: Handles
    private var handle: OpaquePointer { handles.model }
    private var context: OpaquePointer { handles.context }
    private let vocab: OpaquePointer
    private let template: String?
    private let contextSize: Int
    private let batchSize: Int
    /// Whether the context can drop its last tokens: attention caches can, recurrent and
    /// hybrid models (Qwen3.5, Granite 4 H) can't, so they keep a checkpoint instead.
    private let canRollBack: Bool
    /// The tokens in the context now, in order.
    private var cached: [llama_token] = []
    /// For models that can't roll back: the state after the system message, restored when
    /// the next request shares it.
    private var checkpoint: (tokens: [llama_token], state: [UInt8])?
    public private(set) var lastRun = LocalRunStats()

    private static let setUp: Void = {
        llama_backend_init()
        llama_log_set({ _, _, _ in }, nil)
        ggml_log_set({ _, _, _ in }, nil)
    }()

    /// Loads the model file: slow (a second or more) and memory-hungry, so call it off the
    /// main actor after the memory check. `gpuLayers` −1 puts every layer on Metal.
    public init(model: LocalModel, file: URL, gpuLayers: Int32 = -1, threads: Int32 = 4) throws {
        _ = Self.setUp
        var modelParams = llama_model_default_params()
        modelParams.n_gpu_layers = gpuLayers
        guard let handle = llama_model_load_from_file(file.path, modelParams) else { throw LocalModelError.loadFailed }
        var contextParams = llama_context_default_params()
        contextParams.n_ctx = UInt32(model.contextTokens)
        contextParams.n_batch = 512
        contextParams.n_threads = threads
        contextParams.n_threads_batch = threads
        contextParams.no_perf = true
        guard let context = llama_init_from_model(handle, contextParams) else {
            llama_model_free(handle)
            throw LocalModelError.loadFailed
        }
        self.model = model
        handles = Handles(model: handle, context: context)
        vocab = llama_model_get_vocab(handle)
        template = llama_model_chat_template(handle, nil).map { String(cString: $0) }
        contextSize = Int(llama_n_ctx(context))
        batchSize = Int(llama_n_batch(context))
        canRollBack = !llama_model_is_recurrent(handle) && !llama_model_is_hybrid(handle)
    }

    /// The model and context, freed together when the runtime goes.
    private final class Handles: @unchecked Sendable {
        let model: OpaquePointer
        let context: OpaquePointer
        init(model: OpaquePointer, context: OpaquePointer) {
            self.model = model
            self.context = context
        }
        deinit {
            llama_free(context)
            llama_model_free(model)
        }
    }

    public func complete(_ messages: [ChatMessage], grammar: GBNF, maxTokens: Int,
                         onText: @Sendable (String) -> Void) async throws -> String {
        var stats = LocalRunStats()
        let tokens = tokenize(format(messages, addAssistant: true))
        guard tokens.count + maxTokens <= contextSize else { throw AIError.contextTooLarge }
        let systemPrefix = messages.first?.role == .system ? tokenize(format(Array(messages.prefix(1)), addAssistant: false)) : []

        let started = Date()
        stats.promptTokens = tokens.count
        stats.reusedTokens = try prepare(tokens, stablePrefix: tokens.starts(with: systemPrefix) ? systemPrefix.count : 0)
        stats.promptSeconds = Date().timeIntervalSince(started)

        guard let chain = llama_sampler_chain_init(llama_sampler_chain_default_params()) else { throw LocalModelError.grammar }
        defer { llama_sampler_free(chain) }
        let grammarSampler = grammar.text.withCString { text in grammar.root.withCString { llama_sampler_init_grammar(vocab, text, $0) } }
        guard let grammarSampler else { throw LocalModelError.grammar }
        llama_sampler_chain_add(chain, grammarSampler)
        llama_sampler_chain_add(chain, llama_sampler_init_greedy())

        let generating = Date()
        var bytes: [UInt8] = []
        var pending: [UInt8] = []
        for _ in 0..<maxTokens {
            if Task.isCancelled { throw AIError.cancelled }
            let token = llama_sampler_sample(chain, context, -1)
            if llama_vocab_is_eog(vocab, token) { break }
            let piece = self.piece(token)
            bytes += piece
            pending += piece
            if let text = String(bytes: pending, encoding: .utf8) {
                onText(text)
                pending.removeAll()
            }
            try decode([token][...], at: cached.count)
            stats.generatedTokens += 1
        }
        stats.generateSeconds = Date().timeIntervalSince(generating)
        lastRun = stats
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Drops the context's contents (the weights stay loaded).
    public func reset() {
        llama_memory_clear(llama_get_memory(context), true)
        cached.removeAll()
        checkpoint = nil
    }

    /// Makes the context hold `tokens` with logits for the last one, decoding only what
    /// isn't there yet. Returns how many tokens were reused.
    private func prepare(_ tokens: [llama_token], stablePrefix: Int) throws -> Int {
        let memory = llama_get_memory(context)
        var common = zip(cached, tokens).prefix { $0 == $1 }.count
        if common == tokens.count { common -= 1 }  // decode the last token again for its logits
        if common < cached.count {
            if canRollBack, llama_memory_seq_rm(memory, 0, llama_pos(common), -1) {
                cached.removeLast(cached.count - common)
            } else if let checkpoint, checkpoint.tokens.count <= common, tokens.starts(with: checkpoint.tokens) {
                llama_memory_clear(memory, true)
                _ = checkpoint.state.withUnsafeBufferPointer { llama_state_seq_set_data(context, $0.baseAddress, $0.count, 0) }
                cached = checkpoint.tokens
                common = cached.count
            } else {
                llama_memory_clear(memory, true)
                cached.removeAll()
                common = 0
            }
        }
        let reused = common
        if !canRollBack, stablePrefix > common, stablePrefix < tokens.count {
            try decode(tokens[common..<stablePrefix], at: common, wantLogits: false)
            let size = llama_state_seq_get_size(context, 0)
            var state = [UInt8](repeating: 0, count: size)
            _ = state.withUnsafeMutableBufferPointer { llama_state_seq_get_data(context, $0.baseAddress, size, 0) }
            checkpoint = (Array(tokens[..<stablePrefix]), state)
            common = stablePrefix
        }
        try decode(tokens[common...], at: common)
        return reused
    }

    /// Decodes `tokens` at positions from `start`, in batches, with logits for the last one.
    private func decode(_ tokens: ArraySlice<llama_token>, at start: Int, wantLogits: Bool = true) throws {
        guard !tokens.isEmpty else { return }
        guard let batch = llama_batch_ext_init(context) else { throw LocalModelError.decode(-1) }
        defer { llama_batch_ext_free(batch) }
        var position = start
        var index = tokens.startIndex
        while index < tokens.endIndex {
            if Task.isCancelled { throw AIError.cancelled }
            llama_batch_ext_clear(batch)
            let end = min(index + batchSize, tokens.endIndex)
            for i in index..<end {
                let slot = llama_batch_ext_add_token(batch, 0, tokens[i])
                guard slot >= 0 else { throw LocalModelError.decode(slot) }
                var pos = llama_pos(position + i - index)
                _ = llama_batch_ext_set_pos(batch, slot, &pos)
                if wantLogits, i == tokens.endIndex - 1 { _ = llama_batch_ext_set_output_logits(batch, slot, true) }
            }
            let result = llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch)
            guard result == 0 else {
                // Whatever was decoded before the failure may be left; start clean next time.
                reset()
                throw LocalModelError.decode(result)
            }
            cached += tokens[index..<end]
            position += end - index
            index = end
        }
    }

    private func tokenize(_ text: String) -> [llama_token] {
        let utf8 = Array(text.utf8CString)
        var tokens = [llama_token](repeating: 0, count: utf8.count + 8)
        var n = llama_tokenize(vocab, utf8, Int32(utf8.count - 1), &tokens, Int32(tokens.count), true, true)
        if n < 0 {
            tokens = [llama_token](repeating: 0, count: Int(-n))
            n = llama_tokenize(vocab, utf8, Int32(utf8.count - 1), &tokens, Int32(tokens.count), true, true)
        }
        return Array(tokens.prefix(max(0, Int(n))))
    }

    private func piece(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 64)
        var n = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        if n < 0 {
            buffer = [CChar](repeating: 0, count: Int(-n))
            n = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        }
        return buffer.prefix(max(0, Int(n))).map { UInt8(bitPattern: $0) }
    }

    /// The chat in the model's own template (read from the GGUF file), ChatML if llama.cpp
    /// doesn't know it, plus the model's prompt details.
    func format(_ messages: [ChatMessage], addAssistant: Bool) -> String {
        var messages = messages
        if !model.prompt.systemSuffix.isEmpty, messages.first?.role == .system {
            messages[0].content += "\n" + model.prompt.systemSuffix
        }
        let roles = messages.map { strdup($0.role.rawValue) }
        let contents = messages.map { strdup($0.content) }
        defer { (roles + contents).forEach { free($0) } }
        let chat = zip(roles, contents).map { llama_chat_message(role: $0, content: $1) }
        let total = messages.reduce(0) { $0 + $1.content.utf8.count }
        var buffer = [CChar](repeating: 0, count: max(4096, total * 2))
        var n = llama_chat_apply_template(template, chat, chat.count, addAssistant, &buffer, Int32(buffer.count))
        if n > Int32(buffer.count) {
            buffer = [CChar](repeating: 0, count: Int(n) + 1)
            n = llama_chat_apply_template(template, chat, chat.count, addAssistant, &buffer, Int32(buffer.count))
        }
        let text: String
        if n >= 0 {
            text = String(decoding: buffer.prefix(Int(n)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        } else {
            text = messages.map { "<|im_start|>\($0.role.rawValue)\n\($0.content)<|im_end|>\n" }.joined() + (addAssistant ? "<|im_start|>assistant\n" : "")
        }
        return addAssistant ? text + model.prompt.assistantPrefix : text
    }
}
#endif
