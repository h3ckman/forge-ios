// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit
import Testing
import UIKit
import ForgeLocalModel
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
        let shown = ["tour.start", "tour.projects", "tour.printer",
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

    /// The welcome asks nothing about storage (forge D-12 rev 6): intro, AI, printer, tips; its
    /// summary says where new projects save.
    @Test func theWelcomeAsksNothingAboutStorage() throws {
        let welcome = try #require(GuideContent.bundled().entries[ForgeGuides.welcomeID])
        #expect(welcome.steps.map(\.id) == ["about", "ai", "printer", "tips"])
        let footer = try #require(welcome.footer)
        #expect(footer.defaultValue.contains("Library"))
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

    /// The welcome's screens and actions reach the app once it's installed: "Find my printer"
    /// opens Add a printer, and "Export only" works with no printer saved.
    @Test func installedGuidesOpenTheWelcomesScreens() async {
        let guides = testGuides()
        let ai = AIServices(defaults: UserDefaults(suiteName: "forge.ai.tests.\(UUID().uuidString)")!)
        let printers = PrinterLibrary(records: [])
        ForgeGuides.install(on: guides, ai: ai, printers: printers)
        #expect(guides.destination(ForgeGuides.Screen.addPrinter) { _ in } != nil)
        #expect(await guides.perform(ForgeGuides.Action.exportOnly))
        #expect(printers.selected == nil)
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

    /// AI, printer, tips, and the end, with the defaults chosen as on first launch.
    @Test(arguments: [(1, "ai"), (2, "printer"), (3, "tips"), (4, "end")])
    func steps(_ step: Int, _ name: String) async throws {
        let guides = testGuides()
        guides.set("ai.forgeModel.offered", to: true)
        guides.set("ai.forgeModel.downloadSize", to: .string("One 1.3 GB download, over Wi-Fi"))
        guides.set("setup.ai", to: .string("forgeModel"))
        guides.set("setup.printer", to: .string("exportOnly"))
        guides.set("setup.tips", to: .string("on"))
        let image = try await WorkspaceSnapshotTests.render(try welcome(step: step, guides: guides),
                                                            size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "welcome-\(name)")
    }
}

/// A spotlighted tip over a stand-in screen (forge `app-guides-overlay.md`): compact and
/// expanded, light and dark, and with Reduce Transparency and Reduce Motion. References are
/// `Snapshots/spotlight-*.png`.
@Suite("Spotlight snapshots", .serialized) @MainActor struct SpotlightSnapshotTests {
    struct Variant: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        let regular: Bool
        var dark = false
        var reduceTransparency = false
        var reduceMotion = false
        var testDescription: String { name }
    }

    nonisolated static let variants: [Variant] = [
        Variant(name: "compact", size: CGSize(width: 393, height: 852), regular: false),
        Variant(name: "compact-dark", size: CGSize(width: 393, height: 852), regular: false, dark: true),
        Variant(name: "expanded", size: CGSize(width: 1180, height: 820), regular: true),
        Variant(name: "expanded-dark", size: CGSize(width: 1180, height: 820), regular: true, dark: true),
        Variant(name: "compact-reduced", size: CGSize(width: 393, height: 852), regular: false,
                reduceTransparency: true, reduceMotion: true),
    ]

    @Test(arguments: variants)
    func spotlight(_ v: Variant) async throws {
        Tips.showAllTipsForTesting()
        let guides = testGuides()
        guides.donate("create.opened")
        guides.donate("create.opened")
        let view = SpotlightStage()
            .environment(\.appGuides, guides)
            .environment(\.guideReducesTransparency, v.reduceTransparency)
            .environment(\.guideReducesMotion, v.reduceMotion)
        // TipKit makes the tip eligible asynchronously after `showAllTipsForTesting()`.
        let image = try await WorkspaceSnapshotTests.render(view, size: v.size, regular: v.regular, dark: v.dark) {
            guides.tip("create.aiControl")?.shouldDisplay == true
        }
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "spotlight-\(v.name)")
    }

    /// The welcome's opening in dark mode, at both widths.
    @Test(arguments: [("compact", CGSize(width: 393, height: 852), false), ("expanded", CGSize(width: 1180, height: 820), true)])
    func welcomeDark(_ name: String, _ size: CGSize, _ regular: Bool) async throws {
        let guides = testGuides()
        let entry = try #require(guides.walkthrough(ForgeGuides.welcomeID))
        let view = WalkthroughSheet(entry, detents: [.large]).environment(\.appGuides, guides)
        let image = try await WorkspaceSnapshotTests.render(view, size: size, regular: regular, dark: true)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "welcome-\(name)-dark")
    }
}

/// A help page as Settings › Help pages shows it, at both widths (forge-ios#61). References
/// are `Snapshots/help-page-*.png`.
@Suite("Help page snapshots", .serialized) @MainActor struct HelpPageSnapshotTests {
    @Test(arguments: [("compact", CGSize(width: 393, height: 852), false), ("expanded", CGSize(width: 1180, height: 820), true)])
    func gettingStarted(_ name: String, _ size: CGSize, _ regular: Bool) async throws {
        let guides = testGuides()
        let page = try #require(guides.helpPage("getting-started"))
        let view = NavigationStack { HelpView(page) }.environment(\.appGuides, guides)
        let image = try await WorkspaceSnapshotTests.render(view, size: size, regular: regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "help-page-\(name)")
    }
}

/// A plain screen with Create's AI control as the spotlight's target.
private struct SpotlightStage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button("Off · Help · Lead", systemImage: "sparkles") {}
                .buttonStyle(.bordered)
                .guideSpotlight("create.aiControl")
            Spacer()
        }
        .padding(24)
        .padding(.top, 60)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .guideSpotlightHost()
    }
}

/// Discover's home with the tour's first tip, Search's empty state and a licence page, at both widths (forge-ios#61).
/// References are `Snapshots/discover-*.png`, `search-*.png` and `licence-*.png`.
@Suite("Empty states and licences", .serialized) @MainActor struct EmptyStateSnapshotTests {
    nonisolated static let widths: [(String, CGSize, Bool)] = [("compact", CGSize(width: 393, height: 852), false),
                                                   ("expanded", CGSize(width: 1180, height: 820), true)]

    @Test(arguments: widths)
    func discover(_ name: String, _ size: CGSize, _ regular: Bool) async throws {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.loadsImages = false
        await model.load()
        let view = NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }
            .environment(\.appGuides, testGuides())
            .measuresWorkspaceLayout()
        let image = try await WorkspaceSnapshotTests.render(view, size: size, regular: regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "discover-\(name)")
    }

    /// Before anything is typed, Search lists help topics rather than "No Results".
    @Test(arguments: widths)
    func searchBeforeAQuery(_ name: String, _ size: CGSize, _ regular: Bool) async throws {
        let view = NavigationStack { SearchView().navigationTitle("Search") }.environment(\.appGuides, testGuides())
        let image = try await WorkspaceSnapshotTests.render(view, size: size, regular: regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "search-\(name)")
    }

    @Test func qwenLicence() async throws {
        let notice = try #require(ThirdPartyNotice.localModel.first { $0.licence == "Apache-2.0" })
        let view = NavigationStack { LicenceTextView(notice: notice) }
        let image = try await WorkspaceSnapshotTests.render(view, size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "licence-qwen-compact")
    }
}

@Suite("Licence text") struct LicenceTextTests {
    /// Hard-wrapped lines join into paragraphs, with Windows or Unix line endings.
    @Test(arguments: ["\n", "\r\n"])
    func reflowsHardWrappedLines(_ newline: String) {
        let text = ["   Apache License", "   Version 2.0", "", "      \"License\" shall mean the terms",
                    "      and conditions.", "", ""].joined(separator: newline)
        #expect(LicenceTextView.paragraphs(text) == ["Apache License Version 2.0", "\"License\" shall mean the terms and conditions."])
    }

    @Test func everyShippedLicenceHasText() {
        for notice in ThirdPartyNotice.localModel {
            #expect(LicenceTextView.paragraphs(notice.text).count > 1, "\(notice.name)")
        }
    }
}
