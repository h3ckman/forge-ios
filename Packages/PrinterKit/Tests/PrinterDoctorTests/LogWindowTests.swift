// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterDoctor
import PrinterKit

/// What the log viewer leans on for a long log: where the lines read sit in the file,
/// putting earlier bytes in front, and the filter it runs off the main actor.
@Suite("Log windows")
struct LogWindowTests {
    @Test("A tail knows where its first whole line starts in the file")
    func tailOffset() {
        // File: "aaa\nbbb\nccc\n" (12 bytes); the tail read is its last 6: "b\nccc\n".
        let tail = LogText(path: "klippy.log", text: "b\nccc\n", totalBytes: 12, isTail: true)
        #expect(tail.offset == 6)
        let document = LogDocument(source: .klipper, name: "klippy.log", text: tail.text, isTail: true, offset: tail.offset)
        #expect(document.lines == ["ccc"])
        #expect(document.startOffset == 8)
        #expect(LogDocument(source: .klipper, name: "klippy.log", text: "x\n").startOffset == 0)
    }

    @Test("Earlier bytes go in front: the partial line is dropped until the file's start")
    func prepend() {
        let file = "aaa\nbbb\nccc\nddd\n"
        let bytes = Array(file.utf8)
        func read(_ range: Range<Int>) -> LogText {
            LogText(path: "klippy.log", text: String(decoding: bytes[range], as: UTF8.self), totalBytes: bytes.count, offset: range.lowerBound)
        }
        var document = LogDocument(source: .klipper, name: "klippy.log", text: String(decoding: bytes[10...], as: UTF8.self), isTail: true, offset: 10)
        #expect(document.lines == ["ddd"])
        #expect(document.startOffset == 12)

        #expect(document.prepend(read(6..<12)) == 1)   // "b\nccc\n": "b" is cut
        #expect(document.lines == ["ccc", "ddd"])
        #expect(document.startOffset == 8)
        #expect(document.isTail)

        #expect(document.prepend(read(0..<8)) == 2)
        #expect(document.lines == ["aaa", "bbb", "ccc", "ddd"])
        #expect(document.startOffset == 0)
        #expect(!document.isTail)
        #expect(document.prepend(read(0..<4)) == 0)   // nothing is before the start
    }

    @Test("A read that holds no whole line adds nothing")
    func prependNothingWhole() {
        var document = LogDocument(source: .klipper, name: "klippy.log", lines: ["z"], isTail: true, startOffset: 100)
        let text = LogText(path: "klippy.log", text: "middle of a very long line\n", offset: 73)
        #expect(document.prepend(text) == 0)
        #expect(document.startOffset == 100)
    }

    @Test("A host without ranges reads the whole file and keeps the bytes asked for")
    func defaultRange() async throws {
        let host = FakeHost(files: ["klippy.log": "aaa\nbbb\nccc\n"])
        let text = try await host.readLog("klippy.log", bytes: 4..<8)
        #expect(text.text == "bbb\n")
        #expect(text.offset == 4)
        #expect(host.logURL("klippy.log") == nil)
    }

    @Test("The filter keeps the level asked for, the evidence whatever its level, and matches")
    func filter() throws {
        let document = LogDocument(source: .klipper, name: "klippy.log", lines: [
            "Stats 1.0: a", "Unknown command:\"M900\"", "Stats 2.0: b", "echo: hello", "Stats 3.0: c",
        ])
        let levels = document.lines.map { LogLevel.of($0, source: .klipper) }
        #expect(try LogFilter(minimum: .info).lines(of: document, levels: levels) == [2, 4])
        #expect(try LogFilter(minimum: .info, keep: 3...3).lines(of: document, levels: levels) == [2, 3, 4])
        #expect(try LogFilter(minimum: .stats, query: "STATS").lines(of: document, levels: levels) == [1, 3, 5])
        #expect(try LogFilter(minimum: .warning).lines(of: document, levels: levels) == [2])
    }

    @Test("A filter over a big log stops when its task is cancelled and reports progress")
    func cancel() async throws {
        let lines = (0..<400_000).map { "Stats \($0).0: mcu_awake=0.012 extruder: target=0 temp=24.6" }
        let document = LogDocument(source: .klipper, name: "klippy.log", lines: lines)
        let levels = [LogLevel](repeating: .stats, count: lines.count)
        let seen = Progress()
        let task = Task.detached {
            try LogFilter(minimum: .stats, query: "no such text").lines(of: document, levels: levels) { seen.record($0) }
        }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }

        let all = try LogFilter(minimum: .stats, query: "temp=24.6").lines(of: document, levels: levels) { seen.record($0) }
        #expect(all.count == lines.count)
        #expect(seen.last == 1)
    }

    final class Progress: @unchecked Sendable {
        private let lock = NSLock()
        private var values: [Double] = []
        func record(_ value: Double) { lock.withLock { values.append(value) } }
        var last: Double? { lock.withLock { values.last } }
    }
}
