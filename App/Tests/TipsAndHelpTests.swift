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

    /// A search doesn't hide that a package is missing, whether or not it finds something.
    @Test(arguments: [("Thingforge", 2), ("nothing has this name", 2)])
    func searchStillNamesTheMissingPackage(_ query: String, _ sections: Int) async throws {
        var found: [Int] = []
        let page = SettingsLicensesView(licenses: LicensesModel(catalog: .sampleDataWithAFailure), query: query)
        _ = try await AppSnapshot.render(NavigationStack { page }, in: .compact, then: { window in
            let list = try #require(Self.list(in: window))
            found = (0..<list.numberOfSections).map { list.numberOfItems(inSection: $0) }
        })
        #expect(found.count == sections && found.last == 1, "rows in each section: \(found)")
    }

    /// The line under Source Code meets UI-41's 4.5:1, measured from its own pixels.
    @Test(arguments: [Snapshot.Layout.compact, .compactDark])
    func sourceCodesSecondLineIsReadable(_ layout: Snapshot.Layout) async throws {
        var row = CGRect.zero
        let page = List { SettingsSourceCodeRow(source: BuildSource(tag: nil)) }
        let image = try await AppSnapshot.render(page, in: layout, then: { window in
            let list = try #require(Self.list(in: window))
            let cell = try #require(list.visibleCells.first)
            row = cell.convert(cell.bounds, to: window)
        })
        // The words only: not the arrow at the row's end, nor its rounded corners.
        let words = CGRect(x: row.minX + 16, y: row.minY + 6, width: row.width * 0.75, height: row.height - 12)
        let lines = try LineContrast.lines(in: image, area: words)
        try #require(lines.count == 2, "lines of text: \(lines)")
        #expect(lines[1] >= 4.5, "\(layout.name): \(lines[1]):1")
    }

    private static func list(in view: UIView) -> UICollectionView? {
        (view as? UICollectionView) ?? view.subviews.lazy.compactMap { list(in: $0) }.first
    }
}

/// How strongly each line of text in a picture stands out from what's behind it.
private enum LineContrast {
    /// The contrast of each line, top to bottom: its strongest pixel against the area's most common color (WCAG 2's ratio).
    static func lines(in image: UIImage, area: CGRect) throws -> [Double] {
        let scale = image.scale
        let pixels = CGRect(x: area.minX * scale, y: area.minY * scale, width: area.width * scale, height: area.height * scale).integral
        let picture = try #require(image.cgImage?.cropping(to: pixels))
        let (width, height) = (picture.width, picture.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                                 bytesPerRow: width * 4, space: sRGB,
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        func color(_ index: Int) -> [UInt8] { Array(bytes[index * 4..<index * 4 + 3]) }
        let counts = Dictionary((0..<width * height).map { (color($0), 1) }, uniquingKeysWith: +)
        let ground = luminance(try #require(counts.max { $0.value < $1.value }).key)
        var lines: [Double] = []
        var inLine = false
        for y in 0..<height {
            let strongest = (0..<width).map { ratio(luminance(color(y * width + $0)), ground) }.max() ?? 1
            let inked = strongest > 1.15
            if inked { if inLine { lines[lines.count - 1] = max(lines[lines.count - 1], strongest) } else { lines.append(strongest) } }
            inLine = inked
        }
        return lines
    }

    private static func ratio(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }

    private static func luminance(_ color: [UInt8]) -> Double {
        let linear = color.map { byte in
            let value = Double(byte) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}

@Suite("Licence text") struct LicenceTextTests {
    private static func paragraphs(_ words: [String]) -> [SettingsLicenseTextView.Block] { words.map { .paragraph($0) } }

    /// Hard-wrapped lines join into paragraphs, with Windows or Unix line endings.
    @Test(arguments: ["\n", "\r\n"])
    func reflowsHardWrappedLines(_ newline: String) {
        let text = ["   Apache License", "   Version 2.0", "", "      \"License\" shall mean the terms",
                    "      and conditions.", "", ""].joined(separator: newline)
        #expect(SettingsLicenseTextView.blocks(text) == Self.paragraphs(["Apache License Version 2.0", "\"License\" shall mean the terms and conditions."]))
    }

    /// Lines that only draw a rule, as in stb_image's and Arm's texts, separate paragraphs and
    /// aren't read as words.
    @Test func rulesSeparateParagraphs() {
        let text = """
            ------------------------------
            This software is available under
            2 licenses -- choose one.
            ------------------------------
            ALTERNATIVE A - MIT License

            MIT License
            ===========
            Permission is granted.
            """
        #expect(SettingsLicenseTextView.blocks(text) == Self.paragraphs([
            "This software is available under 2 licenses -- choose one.", "ALTERNATIVE A - MIT License", "MIT License", "Permission is granted.",
        ]))
    }

    /// Dashes with an empty line on both sides, as SlicerKit puts between two licenses, are a
    /// divider; under a title they aren't. None is at the text's start or end, or beside another.
    @Test func dashesBetweenLicensesAreADivider() {
        let text = """
            ----------

            First License
            -------------

            Its terms.

            ----------

            ----------

            Second License

            ----------

            """
        #expect(SettingsLicenseTextView.blocks(text) == [
            .paragraph("First License"), .paragraph("Its terms."), .divider, .paragraph("Second License"),
        ])
    }

    /// CGAL's Boost license ends where its MIT one begins, which has no title of its own.
    @Test func cgalsLicensesAreDivided() throws {
        let package = try #require(LicensePackage.linked.first { $0.name == .slicerKit })
        let cgal = try #require(try package.notices().first { $0.id == "cgal" })
        let blocks = SettingsLicenseTextView.blocks(cgal.text)
        let mit = try #require(blocks.indices.first { index in
            guard case .paragraph(let words) = blocks[index], index >= 2, blocks[index - 1] == .divider,
                  case .paragraph(let before) = blocks[index - 2] else { return false }
            return words.hasPrefix("Permission is hereby granted, free of charge") && before.hasSuffix("DEALINGS IN THE SOFTWARE.")
        }, "no divider between the Boost and MIT licenses")
        #expect(blocks[..<mit].contains { $0 == .paragraph("Boost Software License - Version 1.0 - August 17th, 2003") })
    }

    /// Nothing in the app's own texts draws a line of dashes as words, and every divider has text on both sides.
    @Test func noTextShowsItsRules() throws {
        let catalog = try LicenseCatalog(list: .bundled(), packages: LicensePackage.linked, source: .current)
        for notice in catalog.notices {
            let blocks = SettingsLicenseTextView.blocks(notice.text)
            // The lines with a rule and no words, such as the ones in the MPL's box of asterisks.
            let rules = Set(notice.text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) })
                .filter { $0.contains(/[-=]{3,}/) && !$0.contains(/\w/) }
            let drawn = rules.filter { rule in
                blocks.contains { if case .paragraph(let words) = $0 { " \(words) ".contains(" \(rule) ") } else { false } }
            }
            #expect(drawn.isEmpty, "\(notice.name)")
            #expect(blocks.first != .divider && blocks.last != .divider, "\(notice.name)")
            #expect(!zip(blocks, blocks.dropFirst()).contains { $0 == .divider && $1 == .divider }, "\(notice.name)")
        }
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
        #expect(SettingsLicenseTextView.blocks(text) == Self.paragraphs([
            "- CuraEngine, under the GNU Affero General Public License", "Copyright (c) 2016 Scott Lenser",
            "Copyright 2018 Ultimaker B.V.", "- Arc Welder", "Redistributions must keep the above copyright notice.",
        ]))
    }
}
