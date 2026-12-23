// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit
import Testing
import UIKit
import ForgeLocalModel
import ForgeUI
import ProjectFormat
@testable import Forge

/// The tips beside their screens (forge D-49): their ids are TipKit's memory of what was
/// shown, so they never change, and the facts their rules read follow the app.
@Suite("Tips", .serialized) @MainActor struct TipsTests {
    @Test func everyTipKeepsItsID() {
        #expect(TipsSetting.all.map { $0.id } == ["tour.start", "discover.signIn", "tour.printer", "printer.health",
                                               "create.mode.hybrid", "create.mode.scan",
                                               "workspace.gestures", "workspace.firstSlice"])
    }

    /// Show tips off hides every tip: each tip's rules read the switch.
    @Test func showTipsReachesTheRules() {
        let was = TipsSetting.isOn, shown = TipsSetting.showsTips
        defer {
            TipsSetting.isOn = was
            TipsSetting.showsTips = shown
        }
        TipsSetting.isOn = false
        #expect(!TipsSetting.showsTips)
        TipsSetting.isOn = true
        #expect(TipsSetting.showsTips)
    }

    /// The tour's tips wait for the welcome to close.
    @Test func theTourWaitsForTheWelcome() {
        let was = Welcome.hasBeenSeen
        defer { Welcome.hasBeenSeen = was }
        Welcome.hasBeenSeen = false
        #expect(!Welcome.seen)
        Welcome.hasBeenSeen = true
        #expect(Welcome.seen)
    }

    /// The Printer tab's tour tip waits for a printer.
    @Test func thePrinterTipFollowsThePrinters() {
        TourPrinterTip.update(printers: PrinterLibrary(records: []))
        #expect(!TourPrinterTip.printerConfigured)
        TourPrinterTip.update()
    }
}

/// Help pages, Markdown in `App/Resources/Help`.
@Suite("Help pages") struct HelpPageTests {
    @Test func everyTopicTheAppOpensHasAPage() {
        let topics: [HelpTopic] = [.ai, .appearance, .generators, .gettingStarted, .measuring, .plate, .printerDoctor,
                                   .printers, .privacy, .projectsFolder, .slicing, .words, .zeroconf]
        for topic in topics { #expect(HelpPage(topic) != nil, "no help page \(topic.rawValue)") }
        #expect(HelpPage.all.count == topics.count)
    }

    @Test func linksBetweenPagesResolve() {
        for page in HelpPage.all {
            #expect(!page.title.isEmpty && page.title != page.id, "\(page.id) has no title")
            for topic in page.links { #expect(HelpPage(topic) != nil, "\(page.id) links to \(topic.rawValue)") }
        }
    }
}

/// A help page as Settings › Help pages shows it, at both widths (forge-ios#61). References
/// are `Snapshots/help-page-*.png`.
@Suite("Help page snapshots", .serialized) @MainActor struct HelpPageSnapshotTests {
    @Test(arguments: [("compact", CGSize(width: 393, height: 852), false), ("expanded", CGSize(width: 1180, height: 820), true)])
    func gettingStarted(_ name: String, _ size: CGSize, _ regular: Bool) async throws {
        let page = try #require(HelpPage(.gettingStarted))
        let image = try await AppSnapshot.render(NavigationStack { HelpView(page) }, size: size, regular: regular)
        try AppSnapshot.assert(image, named: "help-page-\(name)")
    }
}

@Suite("AI choice") @MainActor struct AIChoiceTests {
    @Test func noAIIsAChoice() {
        let ai = AIServices(defaults: UserDefaults(suiteName: "forge.ai.tests.\(UUID().uuidString)")!)
        ai.choice = .off
        #expect(ai.provider == nil)
        #expect(ai.tier == .none)
        #expect(ai.unavailableReason == nil)
    }
}

/// Settings › Licenses. References are `Snapshots/licenses-*.png`.
@Suite("Licences", .serialized) @MainActor struct LicencesSnapshotTests {
    /// Settings › Licenses, at its top and scrolled to its end, and the Generator Fonts page it
    /// opens (forge-ios#418).
    @Test func licensesPage() async throws {
        for (page, view) in [("licenses", AnyView(SettingsLicensesView())), ("licenses-generator-fonts", AnyView(SettingsGeneratorFontsView()))] {
            for (name, scrolledToEnd) in [("top", false), ("end", true)] {
                let image = try await AppSnapshot.render(NavigationStack { view }, size: CGSize(width: 393, height: 852),
                                                         regular: false, scrolledToEnd: scrolledToEnd)
                try AppSnapshot.assert(image, named: "\(page)-\(name)-compact")
            }
        }
    }
}

@Suite("Licence text") struct LicenceTextTests {
    /// Hard-wrapped lines join into paragraphs, with Windows or Unix line endings.
    @Test(arguments: ["\n", "\r\n"])
    func reflowsHardWrappedLines(_ newline: String) {
        let text = ["   Apache License", "   Version 2.0", "", "      \"License\" shall mean the terms",
                    "      and conditions.", "", ""].joined(separator: newline)
        #expect(SettingsLicenseTextView.paragraphs(text) == ["Apache License Version 2.0", "\"License\" shall mean the terms and conditions."])
    }

    @Test func everyShippedLicenceHasText() {
        for notice in ThirdPartyNotice.localModel {
            #expect(SettingsLicenseTextView.paragraphs(notice.text).count > 1, "\(notice.name)")
        }
    }
}
