// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import LiveActivityShared

@Suite struct PrintActivityStateTests {
    let base = PrintActivityState(phase: .printing, progress: 0.42, layer: 57, layerCount: 140, endsAt: 1_800_000_000,
                                  nozzle: .init(actual: 214.6, target: 215), bed: .init(actual: 60.1, target: 60))

    @Test func smallChangesAreNotWorthAnUpdate() {
        var s = base
        s.progress = 0.425
        s.endsAt = 1_800_000_030
        s.nozzle = .init(actual: 214.8, target: 215)
        #expect(!s.differsNoticeably(from: base))
    }

    @Test(arguments: [
        { (s: inout PrintActivityState) in s.phase = .paused },
        { s in s.layer = 58 },
        { s in s.progress = 0.43 },
        { s in s.endsAt = 1_800_000_090 },
        { s in s.nozzle = .init(actual: 213.2, target: 215) },
        { s in s.bed = nil },
        { s in s.message = "Filament runout" },
    ] as [@Sendable (inout PrintActivityState) -> Void])
    func realChangesAre(change: @Sendable (inout PrintActivityState) -> Void) {
        var s = base
        change(&s)
        #expect(s.differsNoticeably(from: base))
    }

    /// The keys a hub or relay sends (spec/print-activity-state.schema.json).
    @Test func payloadShape() throws {
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(base)) as? [String: Any]
        #expect(json?["phase"] as? String == "printing")
        #expect(json?["endsAt"] as? Double == 1_800_000_000)
        #expect((json?["nozzle"] as? [String: Any])?["target"] as? Double == 215)
        let pushed = #"{"phase":"failed","progress":0.71,"endIsEstimate":false,"message":"Heater fault"}"#
        let decoded = try JSONDecoder().decode(PrintActivityState.self, from: Data(pushed.utf8))
        #expect(decoded.phase == .failed && decoded.phase.isFinal && decoded.message == "Heater fault" && decoded.layer == nil)
    }

    /// The example in spec/ is a payload the app reads.
    @Test func specExample() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../spec/examples/print-activity-state.json")
        let state = try JSONDecoder().decode(PrintActivityState.self, from: Data(contentsOf: url.standardizedFileURL))
        #expect(state.phase == .printing && state.layer == 57 && state.bed?.target == 60)
    }

    @Test func shortFile() {
        #expect(PrintActivityInfo(printerName: "E", file: "gears/carrier_0.2mm.gcode").shortFile == "carrier_0.2mm")
        #expect(PrintActivityInfo(printerName: "E", file: "cube.BGCODE").shortFile == "cube")
        #expect(PrintActivityInfo(printerName: "E", file: "notes.txt").shortFile == "notes.txt")
    }
}
