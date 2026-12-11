// SPDX-License-Identifier: MPL-2.0
import Testing
@testable import PrinterKit

@Suite struct PrintEventTests {
    private func snap(_ state: JobState, file: String? = "cube.gcode", layer: Int? = nil, message: String? = nil,
                      firmware: FirmwareState = .ready) -> PrinterSnapshot {
        PrinterSnapshot(firmware: firmware, job: PrintJob(state: state, file: file, printingTime: 600, layer: layer, message: message))
    }

    private func run(_ snapshots: [PrinterSnapshot]) -> [PrintEvent] {
        var detector = PrintEventDetector()
        return snapshots.flatMap { detector.receive($0) }
    }

    @Test func firstSnapshotIsOnlyTheBaseline() {
        #expect(run([snap(.printing, layer: 1)]).isEmpty)
        #expect(run([snap(.complete)]).isEmpty)
    }

    @Test func aWholePrint() {
        let events = run([
            snap(.idle, file: nil),
            snap(.printing, layer: 1),
            snap(.printing, layer: 1),
            snap(.printing, layer: 2),
            snap(.printing, layer: 3),
            snap(.complete, layer: 40),
        ])
        #expect(events == [
            .started(file: "cube.gcode"),
            .firstLayerDone(file: "cube.gcode"),
            .finished(file: "cube.gcode", printingTime: 600),
        ])
    }

    @Test func pauseAndResume() {
        let events = run([snap(.printing, layer: 5), snap(.paused, message: "Filament runout"), snap(.printing, layer: 5)])
        #expect(events == [.paused(file: "cube.gcode", message: "Filament runout"), .resumed(file: "cube.gcode")])
    }

    @Test func joiningMidPrintDoesNotReportTheFirstLayer() {
        #expect(run([snap(.printing, layer: 12), snap(.printing, layer: 13)]).isEmpty)
    }

    @Test func noLayerNumbersNoFirstLayerEvent() {
        #expect(run([snap(.idle), snap(.printing), snap(.printing)]) == [.started(file: "cube.gcode")])
    }

    @Test func cancelledAndFailed() {
        #expect(run([snap(.printing), snap(.cancelled)]) == [.cancelled(file: "cube.gcode", message: nil)])
        #expect(run([snap(.paused), snap(.cancelled)]) == [.cancelled(file: "cube.gcode", message: nil)])
        let failed = run([snap(.printing), snap(.error, message: nil, firmware: .halted(message: "Heater extruder not heating at expected rate"))])
        #expect(failed == [.failed(file: "cube.gcode", message: "Heater extruder not heating at expected rate")])
    }

    @Test func endingKeepsTheFileWhenTheHostDropsIt() {
        #expect(run([snap(.printing), snap(.cancelled, file: nil)]) == [.cancelled(file: "cube.gcode", message: nil)])
    }

    @Test func aMissingJobIsNotAnEnd() {
        let events = run([snap(.printing, layer: 3), PrinterSnapshot(), snap(.printing, layer: 4)])
        #expect(events.isEmpty)
    }

    @Test func endStatesWithoutAnActiveJobSayNothing() {
        #expect(run([snap(.idle), snap(.complete)]).isEmpty)
        #expect(run([snap(.complete), snap(.cancelled)]).isEmpty)
    }

    @Test func aNewFileIsANewJob() {
        let events = run([snap(.printing, file: "a.gcode", layer: 9), snap(.printing, file: "b.gcode", layer: 1), snap(.printing, file: "b.gcode", layer: 2)])
        #expect(events == [.started(file: "b.gcode"), .firstLayerDone(file: "b.gcode")])
    }

    @Test func afterAFinishedJobTheNextStartsFresh() {
        let events = run([snap(.printing, layer: 50), snap(.complete), snap(.printing, layer: 1), snap(.printing, layer: 2)])
        #expect(events == [.finished(file: "cube.gcode", printingTime: 600), .started(file: "cube.gcode"), .firstLayerDone(file: "cube.gcode")])
        #expect(PrintEvent.finished(file: nil, printingTime: nil).endsJob)
        #expect(!PrintEvent.started(file: nil).endsJob)
    }
}
