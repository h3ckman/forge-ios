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
@MainActor private func testGuides() -> AppGuides {
    let suite = "forge.appGuides.app-tests.\(UUID().uuidString)"
    return AppGuides(content: .bundled(), defaults: UserDefaults(suiteName: suite)!)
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
                     "printer.health", "workspace.gestures", "workspace.firstSlice", "discover.signIn"]
            + CaptureGoal.allCases.map(\.guideTip)
        for id in shown { #expect(content.entries[id]?.kind == .tip, "no tip \(id)") }
        #expect(content.entries[ForgeGuides.welcomeID]?.kind == .walkthrough)
    }

    /// The welcome is one screen that asks nothing (forge D-49, 2026-12-13): what Thingforge
    /// does as three rows and Continue. AI, the printer and tips are asked where they're
    /// needed, and nothing about storage (D-12 rev 6).
    @Test func theWelcomeIsOneScreenThatAsksNothing() throws {
        let welcome = try #require(GuideContent.bundled().entries[ForgeGuides.welcomeID])
        #expect(welcome.steps.map(\.id) == ["about"])
        let about = try #require(welcome.steps.first)
        #expect(about.style == .hero)
        #expect(about.rows.map(\.title.defaultValue) == ["Discover", "Create", "Slice and print"])
        #expect(about.choices.isEmpty)
        #expect(about.next?.defaultValue == "Continue")
        #expect(about.help == "privacy")
        #expect(welcome.finishEarly == nil && welcome.outro == nil && welcome.footer == nil)
    }

    /// The tour's first tip waits for the welcome to close.
    @Test func theTourWaitsForTheWelcome() {
        let guides = testGuides()
        #expect(!guides.eligibleTips.contains("tour.start"))
        guides.set(ForgeGuides.welcomeSeen, to: true)
        #expect(guides.eligibleTips.contains("tour.start"))
        #expect(guides.content.entries["tour.start"]?.title.defaultValue == "Each tab works on its own")
    }

    /// "Export only" works with no printer saved, and the facts follow the printers.
    @Test func installedGuidesReachTheApp() async {
        let guides = testGuides()
        let printers = PrinterLibrary(records: [])
        ForgeGuides.install(on: guides, printers: printers)
        #expect(await guides.perform(ForgeGuides.Action.exportOnly))
        #expect(printers.selected == nil)
        ForgeGuides.update(guides, printers: printers)
        #expect(guides.fact("printer.configured") == .bool(false))
    }

    @Test func noAIIsAChoice() {
        let ai = AIServices(defaults: UserDefaults(suiteName: "forge.ai.tests.\(UUID().uuidString)")!)
        ai.choice = .off
        #expect(ai.provider == nil)
        #expect(ai.tier == .none)
        #expect(ai.unavailableReason == nil)
    }
}

/// The welcome at every layout class (forge D-25): full screen at compact width, a form sheet
/// over a dimmed window at regular width, as `welcomeSheet` presents it. References are
/// `Snapshots/welcome-*.png`, rendered as in `WorkspaceSnapshotTests`.
@Suite("Welcome snapshots", .serialized) @MainActor struct WelcomeSnapshotTests {
    static func welcome(guides: AppGuides, regular: Bool, isRevisit: Bool = false) throws -> some View {
        let entry = try #require(guides.walkthrough(ForgeGuides.welcomeID))
        return WelcomeStage(regular: regular) { WelcomeView(entry: entry, isRevisit: isRevisit) }
            .environment(\.appGuides, guides)
    }

    @Test(arguments: WorkspaceSnapshotTests.cases.filter { !$0.sliced })
    func welcome(_ c: WorkspaceSnapshotTests.Case) async throws {
        let view = try Self.welcome(guides: testGuides(), regular: c.regular)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "welcome-\(c.name)")
    }

    /// Reopened from Settings › Help: the button reads Done.
    @Test func reopened() async throws {
        let view = try Self.welcome(guides: testGuides(), regular: false, isRevisit: true)
        let image = try await WorkspaceSnapshotTests.render(view, size: CGSize(width: 393, height: 852), regular: false)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "welcome-reopened")
    }
}

/// The welcome as presented: the window itself at compact width; at regular width a form
/// sheet (about 580 pt wide) over the dimmed window.
private struct WelcomeStage<Content: View>: View {
    let regular: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if regular {
            GeometryReader { proxy in
                ZStack {
                    Color(.systemGroupedBackground).ignoresSafeArea()
                    Color.black.opacity(0.2).ignoresSafeArea()
                    content
                        .frame(width: min(580, proxy.size.width - 80), height: min(760, proxy.size.height - 80))
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 30)
                }
            }
        } else {
            content
        }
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
        let view = try WelcomeSnapshotTests.welcome(guides: guides, regular: regular)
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

/// Discover's home with the tour's first tip and a licence page, at both widths (forge-ios#61); Search's
/// page before a query is in `SearchSnapshotTests`. References are `Snapshots/discover-*.png` and `licence-*.png`.
@Suite("Empty states and licences", .serialized) @MainActor struct EmptyStateSnapshotTests {
    nonisolated static let widths: [(String, CGSize, Bool)] = [("compact", CGSize(width: 393, height: 852), false),
                                                   ("expanded", CGSize(width: 1180, height: 820), true)]

    @Test(arguments: widths)
    func discover(_ name: String, _ size: CGSize, _ regular: Bool) async throws {
        // The spotlight suite shows every tip for testing; the reference is Discover without one.
        Tips.hideAllTipsForTesting()
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.loadsImages = false
        await model.load()
        let view = NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }
            .environment(\.appGuides, testGuides())
            .measuresWorkspaceLayout()
        let image = try await WorkspaceSnapshotTests.render(view, size: size, regular: regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "discover-\(name)")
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
