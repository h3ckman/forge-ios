// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ForgeUI
import Testing
import PrinterKit
@testable import Forge

@Suite("The Printer tab's status")
struct PrinterDashboardStatusTests {
    private let now = Date(timeIntervalSince1970: 1_765_000_000)

    private func status(_ link: PrinterStore.Link = .connected, firmware: FirmwareState = .ready, job: PrintJob? = nil,
                        progress: Double? = nil, heaters: [Heater] = [], timeLeft: (TimeInterval, Bool)? = nil,
                        lastError: String? = nil) -> PrinterDashboardStatus {
        let snapshot = PrinterSnapshot(firmware: firmware, heaters: heaters, job: job, progress: progress)
        return PrinterDashboardStatus(link: link, snapshot: snapshot, timeLeft: timeLeft.map { (seconds: $0.0, isEstimate: $0.1) },
                                      lastError: lastError, printerName: "Workshop", now: now)
    }

    @Test func notConnectedIsOfflineAndSaysWhy() {
        #expect(status(.idle).state == .offline)
        #expect(status(.idle).stateLabel == nil, "the kit's own word, Not connected")
        #expect(status(.connecting).stateLabel == "Connecting…")
        #expect(status(.reconnecting(2)).stateLabel == "Reconnecting (2)…")
        let failed = status(.failed("No answer from workshop.local."))
        #expect(failed.state == .offline)
        #expect(failed.stateLabel == "Can't Connect")
        #expect(failed.message == "No answer from workshop.local.")
        #expect(failed.title == "Workshop")
    }

    @Test func firmwareTroubleIsAnErrorWithItsOwnWord() {
        let halted = status(firmware: .halted(message: "MCU 'mcu' shutdown: Timer too close"))
        #expect(halted.state == .error)
        #expect(halted.stateLabel == "Halted")
        #expect(halted.message == "MCU 'mcu' shutdown: Timer too close")
        #expect(status(firmware: .starting(message: nil)).stateLabel == "Starting Up")
        #expect(status(firmware: .disconnected(message: nil)).stateLabel == "Firmware Offline")
        #expect(status(firmware: .disconnected(message: nil)).statusLine == "Firmware Offline")
    }

    @Test func printingShowsTheFileLayerAndTimeLeft() {
        let job = PrintJob(state: .printing, file: "parts/benchy.gcode", layer: 42, layerCount: 240)
        let printing = status(job: job, progress: 0.42, timeLeft: (4320, false))
        #expect(printing.state == .printing)
        #expect(printing.title == "benchy.gcode", "the file, without its folder")
        #expect(printing.layer == "Layer 42 of 240")
        #expect(printing.progress == 0.42)
        #expect(printing.timeLeft?.hasSuffix("left") == true)
        #expect(printing.finish?.hasPrefix("Done about") == true)
        #expect(printing.finish?.hasSuffix("printer's estimate") == true)
        #expect(printing.statusLine == "Printing · 42%")
        #expect(status(job: job, progress: 0.42, timeLeft: (4320, true)).finish?.hasSuffix("from file progress") == true)
    }

    @Test func pausedKeepsItsProgress() {
        let paused = status(job: PrintJob(state: .paused, file: "benchy.gcode"), progress: 0.5)
        #expect(paused.state == .paused)
        #expect(paused.progress == 0.5)
        #expect(paused.statusLine == "Paused · 50%")
    }

    @Test func endedJobs() {
        let done = status(job: PrintJob(state: .complete, file: "benchy.gcode"), progress: 1, timeLeft: (0, false))
        #expect(done.state == .done)
        #expect(done.progress == 1)
        #expect(done.timeLeft == nil, "no time left once it's done")
        #expect(done.title == "benchy.gcode")
        let cancelled = status(job: PrintJob(state: .cancelled, file: "benchy.gcode"))
        #expect(cancelled.state == .idle)
        #expect(cancelled.stateLabel == "Cancelled")
        #expect(cancelled.progress == nil)
        let failed = status(job: PrintJob(state: .error, file: "benchy.gcode"))
        #expect(failed.state == .error)
        #expect(failed.stateLabel == "Print Error")
    }

    @Test func readyAndHeating() {
        let cold = [Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 24, target: 0)]
        let ready = status(job: PrintJob(state: .idle), heaters: cold)
        #expect(ready.state == .idle)
        #expect(ready.title == "Workshop", "no job: the printer's name")
        #expect(ready.statusLine == PrinterStateBadge.State.idle.title)
        let warming = [Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 40, target: 60)]
        #expect(status(job: PrintJob(state: .idle), heaters: warming).state == .heating)
        let warm = [Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 30, target: 35)]
        #expect(status(heaters: warm).state == .idle, "a target at about room temperature isn't heating")
    }

    @Test func aJobFromBeforeTheConnectionIsntShown() {
        let stale = status(.failed("Gone."), job: PrintJob(state: .printing, file: "benchy.gcode"), progress: 0.3)
        #expect(stale.state == .offline)
        #expect(stale.title == "Workshop")
        #expect(stale.progress == nil)
    }

    @Test func messagesCollectOnePerLine() {
        let both = status(firmware: .halted(message: "Shutdown."), lastError: "The printer didn't answer.")
        #expect(both.message == "Shutdown.\nThe printer didn't answer.")
        #expect(status().message == nil)
    }
}
