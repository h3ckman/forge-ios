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

/// Settings › Licenses, with made-up package notices so a pin bump doesn't redraw it. References
/// are `Snapshots/licenses-*.png`.
@Suite("Licences", .serialized) @MainActor struct LicencesSnapshotTests {
    nonisolated private static let layouts: [Snapshot.Layout] = [.compact, .compactDark, .compactAX, .expanded]

    private func check(_ page: some View, _ name: String, in layout: Snapshot.Layout, scrolledToEnd: Bool = false) async throws {
        let image = try await AppSnapshot.render(NavigationStack { page }, in: layout, scrolledToEnd: scrolledToEnd)
        try AppSnapshot.assert(image, named: "licenses-\(name)-\(layout.name)")
    }

    @Test(arguments: layouts) func list(_ layout: Snapshot.Layout) async throws {
        try await check(SettingsLicensesView(licenses: LicensesModel(catalog: .sampleData)), "top", in: layout)
    }

    @Test func listEnd() async throws {
        try await check(SettingsLicensesView(licenses: LicensesModel(catalog: .sampleData)), "end", in: .compact, scrolledToEnd: true)
    }

    @Test(arguments: [Snapshot.Layout.compact, .compactAX, .expanded]) func group(_ layout: Snapshot.Layout) async throws {
        try await check(SettingsLicenseGroupView(group: .rustLibraries, licenses: LicensesModel(catalog: .sampleData)), "group", in: layout)
    }

    @Test(arguments: layouts) func text(_ layout: Snapshot.Layout) async throws {
        let notice = try #require(LicenseCatalog.sampleData.notices(in: .rustLibraries).first)
        try await check(SettingsLicenseTextView(notice: notice), "text", in: layout)
    }

    /// One package's texts can't be read: its section says so, and the rest is there.
    @Test func packageFailure() async throws {
        try await check(SettingsLicensesView(licenses: LicensesModel(catalog: .sampleDataWithAFailure)), "failure", in: .compact, scrolledToEnd: true)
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

    /// List items and copyright lines keep lines of their own, as in OrcaSlicer's notice; a
    /// sentence that wraps before the word "copyright" doesn't break there.
    @Test func keepsListItemsAndCopyrightLinesApart() {
        let text = """
            - CuraEngine, under the GNU Affero
              General Public License
              Copyright (c) 2016 Scott Lenser
              Copyright 2018 Ultimaker B.V.
            - Arc Welder

            Redistributions must keep the above
            copyright notice.
            """
        #expect(SettingsLicenseTextView.paragraphs(text) == [
            "- CuraEngine, under the GNU Affero General Public License", "Copyright (c) 2016 Scott Lenser",
            "Copyright 2018 Ultimaker B.V.", "- Arc Welder", "Redistributions must keep the above copyright notice.",
        ])
    }
}
