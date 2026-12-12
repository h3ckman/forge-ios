// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation

/// Forge's own on-device model as an `AIProvider` (forge D-51): free, private, nothing leaves
/// the device (D-24), for devices without Apple Intelligence or features Apple's model fails.
/// Each reply is sampled under a grammar built from the instruction set's schemas
/// (`ConstrainedToolLoop`), so the model can only produce a tool call or the document.
public struct LlamaProvider: AIProvider {
    public static let providerID = "forge.on-device"

    public let model: LocalModel
    public let host: LocalModelHost
    public let loop: ConstrainedToolLoop

    public init(host: LocalModelHost, loop: ConstrainedToolLoop = ConstrainedToolLoop()) {
        model = host.model
        self.host = host
        self.loop = loop
    }

    public var label: AIProviderLabel {
        AIProviderLabel(id: Self.providerID, name: String(localized: "Thingforge on-device model"), model: model.name, leavesDevice: false)
    }

    public func capabilities() async -> AICapabilities {
        if let reason = await host.unavailableReason() { return .unavailable(reason) }
        return AICapabilities(isAvailable: true, contextTokens: model.contextTokens, toolCalls: true, structuredOutput: true, images: false)
    }

    public func generate(_ request: AIRequest) async throws -> AIResult {
        try await generate(request, onEvent: { _ in })
    }

    /// Runs the feature, reporting text as it's sampled and tool calls as they run.
    public func generate(_ request: AIRequest, onEvent: @Sendable (LocalGenerationEvent) -> Void) async throws -> AIResult {
        try request.checkInput()
        let runtime = try await host.runtime()
        do {
            return try await loop.run(request, on: runtime, label: label, onEvent: onEvent)
        } catch is CancellationError {
            throw AIError.cancelled
        }
    }

    public enum Event: Sendable {
        case text(String)
        case toolCall(AIToolCall)
        case finished(AIResult)
    }

    /// The same run as a stream; cancelling the consuming task stops the model.
    public func stream(_ request: AIRequest) -> AsyncThrowingStream<Event, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let result = try await generate(request) { event in
                        switch event {
                        case .text(let text): continuation.yield(.text(text))
                        case .toolCall(let call): continuation.yield(.toolCall(call))
                        }
                    }
                    continuation.yield(.finished(result))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Keeps the model loaded while it's useful and lets go of it when memory is needed: under
/// memory pressure, while slicing (SlicerKit needs the room), and on request. Loading checks
/// the memory budget first; a device that can't fit the model gets a reason, never a crash.
public actor LocalModelHost {
    public typealias Loader = @Sendable (LocalModel, URL) async throws -> any ConstrainedTextModel
    /// Where the model file is, if it's downloaded and checked.
    public typealias Locator = @Sendable () async -> URL?

    public nonisolated let model: LocalModel
    private let locate: Locator
    private let load: Loader
    private let budget: MemoryBudget
    private var loaded: (any ConstrainedTextModel)?
    private var pauses: Set<String> = []
    private var pressureSource: (any DispatchSourceMemoryPressure)?

    public init(model: LocalModel, budget: MemoryBudget = MemoryBudget(), locate: @escaping Locator,
                load: @escaping Loader = LocalModelHost.llamaLoader) {
        self.model = model
        self.budget = budget
        self.locate = locate
        self.load = load
    }

    public var isLoaded: Bool { loaded != nil }

    /// Why the model can't run now, in a sentence for Settings and the AI control.
    public func unavailableReason() async -> String? {
        if let reason = Self.platformReason { return reason }
        if budget.verdict(for: model) == .deviceTooSmall {
            return String(localized: "This device doesn't have enough memory for Thingforge's on-device model.")
        }
        if !pauses.isEmpty { return String(localized: "Paused while Thingforge is slicing.") }
        if await locate() == nil { return String(localized: "Download Thingforge's on-device model in Settings › AI.") }
        return nil
    }

    /// The loaded model, loading it first if the memory budget allows.
    public func runtime() async throws -> any ConstrainedTextModel {
        if let loaded { return loaded }
        if let reason = Self.platformReason { throw AIError.unavailable(reason) }
        guard pauses.isEmpty else { throw AIError.unavailable(String(localized: "Paused while Thingforge is slicing.")) }
        guard let file = await locate() else { throw AIError.unavailable(LocalModelError.notDownloaded.description) }
        switch budget.verdict(for: model) {
        case .fits: break
        case .deviceTooSmall:
            throw AIError.unavailable(String(localized: "This device doesn't have enough memory for Thingforge's on-device model."))
        case .notNow(let needed, let available):
            throw AIError.unavailable(LocalModelError.notEnoughMemory(neededBytes: needed, availableBytes: available).description)
        }
        let runtime = try await load(model, file)
        // A pause may have come in while loading.
        guard pauses.isEmpty else { throw AIError.unavailable(String(localized: "Paused while Thingforge is slicing.")) }
        loaded = runtime
        watchMemoryPressure()
        return runtime
    }

    /// Lets go of the model; the next request loads it again.
    public func unload() {
        loaded = nil
        pressureSource?.cancel()
        pressureSource = nil
    }

    /// Unloads and keeps the model off until `resume(_:)` with the same reason: slicing
    /// starts with `pause("slicing")`.
    public func pause(_ reason: String) {
        pauses.insert(reason)
        unload()
    }

    public func resume(_ reason: String) { pauses.remove(reason) }

    private func watchMemoryPressure() {
        guard pressureSource == nil else { return }
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .global(qos: .utility))
        source.setEventHandler { [weak self] in
            guard let self else { return }
            Task { await self.unload() }
        }
        source.resume()
        pressureSource = source
    }

    public static var platformReason: String? {
        #if !canImport(llama)
        String(localized: "Thingforge's on-device model runs on iPhone, iPad and Mac, not in the Simulator.")
        #elseif targetEnvironment(simulator)
        String(localized: "Thingforge's on-device model runs on iPhone, iPad and Mac, not in the Simulator.")
        #else
        nil
        #endif
    }

    /// Loads the file with llama.cpp, off the caller's thread.
    public static let llamaLoader: Loader = { model, file in
        #if canImport(llama)
        try await Task.detached(priority: .userInitiated) { try LlamaRuntime(model: model, file: file) }.value
        #else
        throw AIError.unavailable(platformReason ?? "")
        #endif
    }
}
