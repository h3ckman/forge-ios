// SPDX-License-Identifier: MPL-2.0
import CryptoKit
import ForgeAI
@testable import ForgeLocalModel
import Foundation
import Testing

/// Replies with scripted text: stands in for llama.cpp, so these tests need no model file.
final class StubRuntime: ConstrainedTextModel, @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [String]
    init(_ replies: [String]) { self.replies = replies }
    func complete(_ messages: [ChatMessage], grammar: GBNF, maxTokens: Int, onText: @Sendable (String) -> Void) async throws -> String {
        try Task.checkCancellation()
        let reply = lock.withLock { replies.removeFirst() }
        for piece in reply.split(separator: ",", omittingEmptySubsequences: false).map(String.init) { onText(piece) }
        return reply
    }
}

final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    func increment() { lock.withLock { n += 1 } }
    var value: Int { lock.withLock { n } }
}

func testModel(footprint: Int64 = 1 << 30) -> LocalModel {
    LocalModel(id: "test", name: "Test 1B", author: "Tests", licence: "MIT", source: URL(string: "https://example.com")!,
               fileName: "test.gguf", byteCount: 5, sha256: SHA256.hash(data: Data("hello".utf8)).map { String(format: "%02x", $0) }.joined(),
               download: URL(string: "https://example.com/test.gguf")!, assetPackID: "test", contextTokens: 4096, footprintBytes: footprint)
}

let file = URL(fileURLWithPath: "/tmp/test.gguf")
let roomy = MemoryBudget(available: { 4 << 30 }, physical: 8 << 30)

@Suite("Memory budget")
struct MemoryBudgetTests {
    @Test func smallDevicesAreToldNeverAndBusyOnesNotNow() {
        let model = testModel(footprint: 1_450 << 20)
        #expect(MemoryBudget(available: { 3 << 30 }, physical: 6 << 30).verdict(for: model) == .fits)
        // A 3 GB iPhone can't hold it next to the app at all.
        #expect(MemoryBudget(available: { 2 << 30 }, physical: 3 << 30).verdict(for: model) == .deviceTooSmall)
        // A 4 GB iPhone can, when the app isn't holding a big plate.
        #expect(MemoryBudget(available: { 2_000 << 20 }, physical: 4 << 30).verdict(for: model) == .fits)
        #expect(MemoryBudget(available: { 1_200 << 20 }, physical: 4 << 30).verdict(for: model)
                == .notNow(neededBytes: (1_450 << 20) + (300 << 20), availableBytes: 1_200 << 20))
    }

    @Test func footprintIsMeasured() { #expect(MemoryBudget.footprint() > 0) }
}

@Suite("Model host")
struct LocalModelHostTests {
    @Test func loadsOnceAndExplainsWhatsMissing() async throws {
        let loads = Counter()
        let missing = LocalModelHost(model: testModel(), budget: roomy, locate: { nil }, load: { _, _ in loads.increment(); return StubRuntime([]) })
        await #expect(throws: AIError.self) { _ = try await missing.runtime() }
        #expect(loads.value == 0)
        guard LocalModelHost.platformReason == nil else { return }
        #expect(await missing.unavailableReason()?.contains("Download") == true)

        let host = LocalModelHost(model: testModel(), budget: roomy, locate: { file }, load: { _, _ in loads.increment(); return StubRuntime([]) })
        _ = try await host.runtime()
        _ = try await host.runtime()
        #expect(loads.value == 1)
        #expect(await host.unavailableReason() == nil)
    }

    @Test func slicingPausesAndUnloads() async throws {
        guard LocalModelHost.platformReason == nil else { return }
        let loads = Counter()
        let host = LocalModelHost(model: testModel(), budget: roomy, locate: { file }, load: { _, _ in loads.increment(); return StubRuntime([]) })
        _ = try await host.runtime()
        await host.pause("slicing")
        #expect(await host.isLoaded == false)
        await #expect(throws: AIError.self) { _ = try await host.runtime() }
        #expect(await host.unavailableReason()?.contains("slicing") == true)
        await host.resume("slicing")
        _ = try await host.runtime()
        #expect(loads.value == 2)
    }

    @Test func notEnoughMemoryNowIsAnErrorNotACrash() async throws {
        guard LocalModelHost.platformReason == nil else { return }
        let tight = MemoryBudget(available: { 200 << 20 }, physical: 8 << 30)
        let host = LocalModelHost(model: testModel(), budget: tight, locate: { file }, load: { _, _ in StubRuntime([]) })
        do {
            _ = try await host.runtime()
            Issue.record("loaded without memory")
        } catch let error as AIError {
            guard case .unavailable(let message) = error else { Issue.record("\(error)"); return }
            #expect(message.contains("memory"))
        }
    }
}

@Suite("Llama provider")
struct LlamaProviderTests {
    @Test func runsAFeatureAndNamesTheModel() async throws {
        guard LocalModelHost.platformReason == nil else { return }
        let feature = try FillTemplateFeature.bundled()
        let runtime = StubRuntime([
            #"{"tool":"get_template","input":{"id":"knob"}}"#,
            #"{"answer":{"templateId":"knob","fit":"good","parameters":[],"questions":["What is the shaft diameter, in mm?"],"summary":"A knob."}}"#,
        ])
        let provider = LlamaProvider(host: LocalModelHost(model: testModel(), budget: roomy, locate: { file }, load: { _, _ in runtime }))
        #expect(provider.label.id == "forge.on-device")
        #expect(provider.label.model == "Test 1B")
        #expect(provider.label.leavesDevice == false)
        #expect(await provider.capabilities().isAvailable)

        var texts = 0, finished: AIResult?
        for try await event in provider.stream(feature.request(feature.input(description: "A knob", measurements: []))) {
            switch event {
            case .text: texts += 1
            case .toolCall(let call): #expect(call.name == "get_template")
            case .finished(let result): finished = result
            }
        }
        #expect(texts > 2)
        #expect(finished?.output["templateId"] == .string("knob"))
    }

    @Test func cancellingTheStreamStopsTheRun() async throws {
        guard LocalModelHost.platformReason == nil else { return }
        let feature = try FillTemplateFeature.bundled()
        let provider = LlamaProvider(host: LocalModelHost(model: testModel(), budget: roomy, locate: { file }, load: { _, _ in StubRuntime([]) }))
        let task = Task { try await provider.generate(feature.request(feature.input(description: "A knob", measurements: []))) }
        task.cancel()
        await #expect(throws: (any Error).self) { _ = try await task.value }
    }
}

/// Serves a file from memory, as if it were downloaded.
struct FakeSource: LocalModelSource {
    let directory: URL
    let contents: Data

    func fetch(_ model: LocalModel, network: LocalModelSourceNetwork, progress: @escaping @Sendable (Double) -> Void) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        progress(0.5)
        try contents.write(to: directory.appendingPathComponent(model.fileName))
        progress(1)
    }

    func verify(_ model: LocalModel) async -> Bool { await GitHubReleaseSource(directory: directory).verify(model) }
    func verifiedFile(for model: LocalModel) async -> URL? { await GitHubReleaseSource(directory: directory).verifiedFile(for: model) }
    func remove(_ model: LocalModel) async throws { try await GitHubReleaseSource(directory: directory).remove(model) }
}

@MainActor
@Suite("Model store")
struct LocalModelStoreTests {
    func folder() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("forge-model-\(UUID().uuidString)") }

    func settle(_ store: LocalModelStore) async {
        for _ in 0..<200 {
            switch store.state {
            case .ready, .failed, .notDownloaded: return
            default: try? await Task.sleep(for: .milliseconds(10))
            }
        }
    }

    @Test func downloadsChecksAndDeletes() async throws {
        let directory = folder()
        let store = LocalModelStore(model: testModel(), directory: directory, source: FakeSource(directory: directory, contents: Data("hello".utf8)),
                                    defaults: UserDefaults(suiteName: UUID().uuidString)!, isLowPower: { false })
        await store.refresh()
        #expect(store.state == .notDownloaded)
        store.download()
        await settle(store)
        #expect(store.state == .ready)
        #expect(await store.locate()?.lastPathComponent == "test.gguf")
        try await store.delete()
        #expect(store.state == .notDownloaded)
        #expect(await store.locate() == nil)
    }

    @Test func aDamagedDownloadIsRejectedAndRemoved() async throws {
        let directory = folder()
        let store = LocalModelStore(model: testModel(), directory: directory, source: FakeSource(directory: directory, contents: Data("hellO".utf8)),
                                    defaults: UserDefaults(suiteName: UUID().uuidString)!, isLowPower: { false })
        store.download()
        await settle(store)
        #expect(store.state == .failed(LocalModelError.checksumMismatch.description))
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("test.gguf").path))
    }

    @Test func lowPowerModeWaitsUnlessAskedAnyway() async throws {
        let directory = folder()
        let store = LocalModelStore(model: testModel(), directory: directory, source: FakeSource(directory: directory, contents: Data("hello".utf8)),
                                    defaults: UserDefaults(suiteName: UUID().uuidString)!, isLowPower: { true })
        store.download()
        guard case .waiting = store.state else { Issue.record("started in Low Power Mode"); return }
        store.download(anyway: true)
        await settle(store)
        #expect(store.state == .ready)
    }

    @Test func cellularIsOffUntilAllowedAndRemembered() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let store = LocalModelStore(model: testModel(), directory: folder(), defaults: defaults)
        #expect(store.allowsCellular == false)
        store.allowsCellular = true
        #expect(LocalModelStore(model: testModel(), directory: folder(), defaults: defaults).allowsCellular)
    }

    @Test func theShippedModelHasItsNotices() throws {
        #expect(LocalModel.forge.sha256.count == 64)
        #expect(LocalModel.forge.download.host() == "github.com")
        #expect(try LocalModelNotices.text(for: "llama-cpp").contains("Permission is hereby granted"))
        #expect(try LocalModelNotices.text(for: "llama-cpp").contains("Pillow is the friendly PIL fork."))
        for id in ["llamafile", "yarn", "ggllm-cpp", "arm-optimized-routines", "fp16", "deepseek", "transformers", "unicode-data",
                   "plamo-2", "carbon", "sentencepiece", "darts-clone", "huggingface-tokenizers", "guided-diffusion"] {
            #expect(try !LocalModelNotices.text(for: id).isEmpty)
        }
        #expect(try LocalModelNotices.text(for: "qwen3-5-2b").contains("Apache License"))
        #expect(throws: LocalModelNotices.MissingText(id: "something-else")) { try LocalModelNotices.text(for: "something-else") }
    }
}

@Suite("Packs by device")
struct PackTests {
    @Test func eachDeviceGetsTheLargestPackItFits() {
        var small = testModel(), large = testModel()
        small.id = "small"; small.minimumPhysicalMemory = 3_584 << 20
        large.id = "large"; large.minimumPhysicalMemory = 7_680 << 20
        let packs = [small, large]
        #expect(LocalModel.forDevice(physicalMemory: 4 << 30, packs: packs).id == "small")
        #expect(LocalModel.forDevice(physicalMemory: 8 << 30, packs: packs).id == "large")
        // Below every floor: the smallest, which the memory budget then explains it can't run.
        #expect(LocalModel.forDevice(physicalMemory: 3 << 30, packs: packs).id == "small")
        #expect(MemoryBudget(available: { 3 << 30 }, physical: 3 << 30).verdict(for: small) == .deviceTooSmall)
        #expect(LocalModel.forDevice(physicalMemory: 16 << 30) == .forge)
    }
}
