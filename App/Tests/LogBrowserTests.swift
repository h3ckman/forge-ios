// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import PrinterDoctor
import PrinterKit
@testable import Forge

/// The log viewer on a printer-sized log (forge-ios#104): "Show in the log" froze the app
/// because every line was filtered on the main actor and handed to one List. The main actor
/// must stay free while a long log is filtered or searched, and only hold a page of rows.
@Suite("Log browser", .serialized) @MainActor struct LogBrowserTests {
    /// About 40 MB of Klipper's log: 400 000 lines, an error near the end.
    nonisolated static let big: (document: LogDocument, levels: [LogLevel], error: Int) = {
        var lines: [String] = []
        lines.reserveCapacity(400_001)
        for i in 0..<400_000 {
            lines.append(i % 50 == 0 ? "echo: G1 X\(i % 220) Y\(i % 220) F6000"
                : "Stats \(i).0: gcodein=0 mcu: mcu_awake=0.012 bytes_write=\(i * 40) heater_bed: target=0 temp=24.1 extruder: target=0 temp=24.6 pwm=0.000")
        }
        let error = 399_000
        lines[error - 1] = "Extrude below minimum temp"
        let document = LogDocument(source: .klipper, name: "klippy.log", lines: lines, isTail: true, startOffset: 60_000_000)
        return (document, lines.map { LogLevel.of($0, source: .klipper) }, error)
    }()

    /// Runs `work` and measures the longest the main actor went without a turn meanwhile.
    private func longestStall(until done: () -> Bool, _ work: () -> Void) async -> Duration {
        let clock = ContinuousClock()
        var last = clock.now, worst = Duration.zero
        work()
        let started = clock.now
        while !done(), clock.now - started < .seconds(30) {
            try? await Task.sleep(for: .milliseconds(2))
            let now = clock.now
            worst = max(worst, now - last)
            last = now
        }
        return worst
    }

    @Test("Opening a 400 000-line log at its evidence keeps the main actor free and shows a page")
    func opensAtEvidence() async {
        let big = Self.big
        let browser = LogBrowser(document: big.document, levels: big.levels, highlight: big.error...big.error, minimum: .info, reader: nil)
        let stall = await longestStall(until: { browser.work == .idle && !browser.rows.isEmpty }) { browser.start() }
        #expect(stall < .milliseconds(250), "the main actor stalled for \(stall)")
        #expect(browser.rows.count <= LogBrowser.page)
        #expect(browser.rows.contains { $0.id == big.error && $0.marked })
        #expect(browser.scrollTarget == big.error)
        #expect(browser.matchCount == 8_000 + 1)
        #expect(browser.hasEarlier)
    }

    @Test("Everything and a search over the whole log run off the main actor; the window stays a page")
    func filterAndSearch() async {
        let big = Self.big
        let browser = LogBrowser(document: big.document, levels: big.levels, highlight: big.error...big.error, minimum: .info, reader: nil)
        browser.start()
        while browser.work != .idle { try? await Task.sleep(for: .milliseconds(5)) }

        var stall = await longestStall(until: { browser.work == .idle }) { browser.show(minimum: .stats) }
        #expect(stall < .milliseconds(250), "the main actor stalled for \(stall)")
        #expect(browser.matchCount == 400_000)
        #expect(browser.rows.count <= LogBrowser.page)
        #expect(browser.rows.contains { $0.id == big.error })

        stall = await longestStall(until: { browser.work == .idle }) { browser.search("x20 y20 f") }
        #expect(stall < .milliseconds(250), "the main actor stalled for \(stall)")
        #expect(browser.rows.allSatisfy { $0.text.localizedCaseInsensitiveContains("X20 Y20 F") || $0.marked })
        #expect(browser.matchCount > 1)
    }

    @Test("More lines come a page at a time, keeping the place")
    func paging() async {
        let big = Self.big
        let browser = LogBrowser(document: big.document, levels: big.levels, highlight: big.error...big.error, minimum: .stats, reader: nil)
        browser.start()
        while browser.work != .idle { try? await Task.sleep(for: .milliseconds(5)) }
        let first = browser.rows.first?.id
        browser.showEarlier()
        #expect(browser.rows.count <= 2 * LogBrowser.page)
        #expect(browser.scrollTarget == first)
        while browser.hasLater { browser.showLater() }
        #expect(browser.rows.last?.id == 400_000)
        #expect(!browser.hasLater)
    }

    @Test("Stop cancels a search; the last results stay")
    func cancel() async {
        let big = Self.big
        let browser = LogBrowser(document: big.document, levels: big.levels, highlight: nil, minimum: .stats, reader: nil)
        browser.start()
        while browser.work != .idle { try? await Task.sleep(for: .milliseconds(5)) }
        let rows = browser.rows
        browser.search("no such text anywhere")
        browser.cancel()
        #expect(browser.work == .idle)
        try? await Task.sleep(for: .milliseconds(300))
        #expect(browser.rows == rows)
    }

    @Test("Earlier lines come from the printer by byte range and go in front; the evidence moves with them")
    func readsEarlier() async throws {
        let printer = PreviewDoctorPrinter(klippyBytes: 3_000_000)
        let tail = try await printer.readLog("klippy.log", lastBytes: 500_000)
        let document = LogDocument(source: .klipper, name: "klippy.log", text: tail.text, isTail: true, offset: tail.offset)
        let levels = document.lines.map { LogLevel.of($0, source: .klipper) }
        let error = try #require(document.lines.firstIndex(of: "Extrude below minimum temp")) + 1
        let browser = LogBrowser(document: document, levels: levels, highlight: error...error, minimum: .warning, reader: printer)
        browser.start()
        while browser.work != .idle { try? await Task.sleep(for: .milliseconds(5)) }
        #expect(browser.canLoadEarlier)

        browser.loadEarlier()
        #expect(browser.work == .loadingEarlier)
        while browser.work != .idle { try? await Task.sleep(for: .milliseconds(5)) }
        #expect(browser.failure == nil)
        let added = browser.document.lines.count - document.lines.count
        #expect(added > 0)
        #expect(browser.document.startOffset ?? 0 < document.startOffset ?? 0)
        #expect(browser.rows.contains { $0.id == error + added && $0.marked })
        #expect(browser.document.line(error + added) == "Extrude below minimum temp")
    }
}
