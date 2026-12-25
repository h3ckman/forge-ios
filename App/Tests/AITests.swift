// SPDX-License-Identifier: AGPL-3.0-only
import ForgeAI
import ForgeLocalModel
import Foundation
import ProjectFormat
import Testing
@testable import Forge

@Suite("AI in the app (forge D-51)") @MainActor
struct AITests {
    let feature = try! FillTemplateFeature.bundled()

    func services(onDevice available: Bool, keys: MemoryKeyStore = MemoryKeyStore(),
                  defaults: UserDefaults = UserDefaults(suiteName: "ai-tests-\(UUID().uuidString)")!) -> AIServices {
        let stub = StubProvider(label: AIProviderLabel(id: "apple.on-device", name: "Apple on device", leavesDevice: false), available: available) { _ in .null }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ai-tests-\(UUID().uuidString)")
        return AIServices(keys: keys, defaults: defaults, onDevice: stub, localStore: LocalModelStore(directory: folder, defaults: defaults))
    }

    @Test func theTierFollowsTheChosenModel() async throws {
        let off = services(onDevice: false)
        await off.refresh()
        #expect(off.choice == .automatic)
        #expect(off.tier == .none)
        #expect(off.unavailableReason != nil)

        let on = services(onDevice: true)
        await on.refresh()
        #expect(on.tier == .onDevice)

        on.choice = .claude
        #expect(on.tier == .none)
        try on.saveClaudeKey("  sk-test-not-a-real-key  ")
        #expect(on.hasClaudeKey)
        #expect(on.tier == .cloud)
        #expect(on.provider?.label.leavesDevice == true)
        try on.removeClaudeKey()
        #expect(on.tier == .none)
    }

    @Test func automaticPrefersApplesModelThenForgesAndExplainsWhenNeitherIsReady() async throws {
        let apple = services(onDevice: true)
        await apple.refresh()
        #expect(apple.provider(for: FillTemplateFeature.id)?.label.id == "apple.on-device")
        #expect(apple.automaticChoice == "Apple on device")
        // A feature Apple's model fails its evals on isn't offered on it.
        #expect(apple.provider(for: CSGProgramFeature.id) == nil)

        // No Apple Intelligence and Forge's model not downloaded (or, in the Simulator, not runnable).
        let neither = services(onDevice: false)
        await neither.refresh()
        #expect(neither.provider == nil)
        #expect(neither.forgeModel?.isAvailable == false)
        #expect(neither.forgeModel?.unavailableReason?.isEmpty == false)
        #expect(neither.local.label.name == "Thingforge on-device model")
        #expect(neither.local.label.model == LocalModel.forge.name)
        neither.choice = .forgeOnDevice
        #expect(neither.unavailableReason == neither.forgeModel?.unavailableReason)
    }

    @Test func theEarlierOnDeviceChoiceStillMeansApple() {
        let defaults = UserDefaults(suiteName: "ai-tests-\(UUID().uuidString)")!
        defaults.set("onDevice", forKey: "ai.provider")
        #expect(services(onDevice: true, defaults: defaults).choice == .appleOnDevice)
    }

    @Test func onlyMeasurementsAreSentAsFacts() {
        let session = CaptureSession(tier: .onDevice)
        session.addTyped(38, label: "Headband width")
        session.add(DimensionReading(valueMM: 12, source: .aiInferred, aiProvider: "Claude"), label: "Reach")
        session.add(DimensionReading(valueMM: 27, source: .lidar, toleranceMM: 6), label: "Desk thickness")
        #expect(session.measurementsForAI.map(\.label) == ["Headband width", "Desk thickness"])
        #expect(session.measurementsForAI.last?.source == "lidar")
    }

    @Test func applyingASuggestionAddsAIValuesNamingTheModelAndKeepsMeasurements() throws {
        let session = CaptureSession(tier: .onDevice)
        session.addTyped(38, label: "Width of the hook arm")
        let proposal = TemplateProposal(json: try JSONValue.parse("""
        {"templateId":"wall-hook","fit":"good","parameters":[
          {"name":"hook_width","number":38,"basis":"measured"},
          {"name":"reach","number":45,"basis":"inferred"},
          {"name":"mount","option":"adhesive","basis":"inferred"}],"questions":[],"summary":"A hook."}
        """))
        let filled = FilledTemplate(template: feature.catalog["wall-hook"]!, proposal: proposal, measurementsMM: [38])
        let label = AIProviderLabel(id: "apple.on-device", name: "Apple on device", leavesDevice: false)
        #expect(session.apply(filled, from: label).count == 1)

        let reach = try #require(session.record.dimensions.first { $0.label == "How far the hook sticks out from the wall" })
        #expect(reach.best?.ai == true)
        #expect(reach.best?.aiProvider == "Apple on device")
        #expect(ReadingText.full(reach.best!, locale: Locale(identifier: "en_US_POSIX")) == "45.0 mm, AI-inferred, Apple on device")
        let width = try #require(session.record.dimensions.first { $0.label == "Width of the hook arm" })
        #expect(width.readings.count == 1)
        #expect(width.best?.ai == false)
    }

    /// The sheet showed millimeters to someone who chose inches (h3ckman/forge-ios#412).
    @Test func aSuggestionShowsLengthsInThePersonsUnit() throws {
        let filled = FilledTemplate(template: feature.catalog["wall-hook"]!, proposal: TemplateProposal(json: try JSONValue.parse("""
        {"templateId":"wall-hook","fit":"good","parameters":[{"name":"reach","number":50.8,"basis":"inferred"}],"questions":[],"summary":"A hook."}
        """)))
        let reach = try #require(filled["reach"])
        let locale = Locale(identifier: "en_US")
        #expect(reach.text(in: DisplayUnits(length: .inches, locale: locale)) == "2 in")
        #expect(reach.text(in: DisplayUnits(length: .millimeters, locale: locale)) == "50.8 mm")
    }

    @Test func theAssistantAsksTheProviderAndChecksTheAnswer() async throws {
        let session = CaptureSession(tier: .onDevice)
        session.description = "Spacer for an M5 bolt, 12 mm tall"
        let provider = StubProvider { request in
            #expect(request.assistance == "help")
            #expect(request.input["description"]?.stringValue == "Spacer for an M5 bolt, 12 mm tall")
            return try JSONValue.parse(#"{"templateId":"round-spacer","fit":"good","parameters":[{"name":"height","number":12,"basis":"described"}],"questions":[],"summary":"A 12 mm spacer."}"#)
        }
        let assistant = TemplateAssistant()
        assistant.suggest(for: session, provider: provider, feature: feature)
        for _ in 0..<100 {
            if case .done = assistant.state { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        guard case .done(let suggestion) = assistant.state else {
            Issue.record("no suggestion: \(assistant.state)")
            return
        }
        #expect(suggestion.filled?.template.id == "round-spacer")
        #expect(suggestion.filled?["height"]?.origin == .described)
    }

    @Test func aFailureIsExplainedNotThrown() async throws {
        let session = CaptureSession(tier: .onDevice)
        session.description = "a hook"
        let assistant = TemplateAssistant()
        assistant.suggest(for: session, provider: StubProvider { _ in throw AIError.authenticationFailed }, feature: feature)
        for _ in 0..<100 {
            if case .failed = assistant.state { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        guard case .failed(let message) = assistant.state else {
            Issue.record("expected a failure")
            return
        }
        #expect(message.contains("API key"))
    }
}
