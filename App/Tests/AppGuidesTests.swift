// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
import ForgeUI
import ProjectFormat
@testable import Forge

/// A guides store over the shipped content, with its own defaults so tests never see
/// what the simulator's app recorded.
@MainActor private func testGuides(deviceModel: Bool = true) -> AppGuides {
    let suite = "forge.appGuides.app-tests.\(UUID().uuidString)"
    let guides = AppGuides(content: .bundled(), defaults: UserDefaults(suiteName: suite)!)
    guides.set("ai.deviceModel.available", to: deviceModel)
    return guides
}

@Suite("App guides paths") @MainActor struct AppGuidesPathsTests {
    /// Every app action and screen the content names is one the app handles (forge D-49:
    /// content adds entries, the app provides the names).
    @Test func contentNamesOnlyWhatTheAppProvides() {
        let content = GuideContent.bundled()
        #expect(content.problems().isEmpty, "\(content.problems())")
        for entry in content.entries.values {
            for action in entry.actions.compactMap(\.perform) + entry.steps.compactMap(\.doIt) {
                #expect(ForgeGuides.actions.contains(action), "\(entry.id): unknown action \(action)")
            }
            for choice in entry.steps.flatMap(\.choices) {
                if let action = choice.perform { #expect(ForgeGuides.actions.contains(action), "\(entry.id): unknown action \(action)") }
                if let screen = choice.opens { #expect(ForgeGuides.screens.contains(screen), "\(entry.id): unknown screen \(screen)") }
            }
        }
    }

    /// Every tip the app's screens show exists in the content.
    @Test func everyTipTheScreensShowExists() {
        let content = GuideContent.bundled()
        let shown = ["tour.start", "tour.projects", "tour.printer", "printer.exportOnly", "printer.discovery.zeroconf",
                     "printer.health", "create.modes", "create.aiControl", "workspace.gestures", "workspace.firstSlice"]
            + CaptureMode.allCases.map { "create.mode.\($0.rawValue)" }
        for id in shown { #expect(content.entries[id]?.kind == .tip, "no tip \(id)") }
        #expect(content.entries[ForgeGuides.welcomeID]?.kind == .walkthrough)
    }

    /// The welcome asks no permission and needs nothing: every step but the first can be
    /// skipped, and "Just start" ends it on the first.
    @Test func theWelcomeIsSkippable() throws {
        let welcome = try #require(GuideContent.bundled().entries[ForgeGuides.welcomeID])
        #expect(welcome.finishEarly != nil)
        #expect(welcome.steps.first?.next != nil)
        #expect(welcome.steps.dropFirst().allSatisfy { $0.skippable })
    }

    /// The AI step stays out when the device has no AI to offer; the tour waits for the welcome.
    @Test func rulesFollowTheDevice() throws {
        let welcome = try #require(GuideContent.bundled().entries[ForgeGuides.welcomeID])
        let ai = try #require(welcome.steps.first { $0.id == "ai" })
        #expect(testGuides(deviceModel: true).holds(ai.when))
        #expect(!testGuides(deviceModel: false).holds(ai.when))

        let guides = testGuides()
        #expect(!guides.eligibleTips.contains("tour.start"))
        guides.set(ForgeGuides.welcomeSeen, to: true)
        #expect(guides.eligibleTips.contains("tour.start"))
    }

    @Test func noAIIsAChoice() {
        let ai = AIServices(defaults: UserDefaults(suiteName: "forge.ai.tests.\(UUID().uuidString)")!)
        ai.choice = .off
        #expect(ai.provider == nil)
        #expect(ai.tier == .none)
        #expect(ai.unavailableReason == nil)
    }
}

/// The welcome's screens at every layout class (forge D-25), the first one at each, the
/// rest on a phone. References are `Snapshots/welcome-*.png`, rendered as in
/// `WorkspaceSnapshotTests`.
@Suite("Welcome snapshots", .serialized) @MainActor struct WelcomeSnapshotTests {
    private func welcome(step: Int, guides: AppGuides) throws -> some View {
        let entry = try #require(guides.walkthrough(ForgeGuides.welcomeID))
        return WalkthroughSheet(entry, startingAt: step, detents: [.large])
            .environment(\.appGuides, guides)
    }

    @Test(arguments: WorkspaceSnapshotTests.cases.filter { !$0.sliced })
    func firstScreen(_ c: WorkspaceSnapshotTests.Case) async throws {
        let view = try welcome(step: 0, guides: testGuides())
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "welcome-\(c.name)")
    }

    /// AI, printer, projects, tips, and the end, with the defaults chosen as on first launch.
    @Test(arguments: [(1, "ai"), (2, "printer"), (3, "projects"), (4, "tips"), (5, "end")])
    func steps(_ step: Int, _ name: String) async throws {
        let guides = testGuides()
        guides.set("setup.ai", to: .string("device"))
        guides.set("setup.printer", to: .string("exportOnly"))
        guides.set("setup.projects", to: .string("thisDevice"))
        guides.set("setup.tips", to: .string("on"))
        let image = try await WorkspaceSnapshotTests.render(try welcome(step: step, guides: guides),
                                                            size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "welcome-\(name)")
    }
}
