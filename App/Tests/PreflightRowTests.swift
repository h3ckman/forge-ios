// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import PrinterKit
@testable import Forge

/// Before Printing's rows: each check's outcome becomes a row with its own symbol and words
/// (UI-42), and only warnings and confirmations ask for a tick.
@Suite("Preflight rows")
struct PreflightRowTests {
    private func row(_ check: PreflightCheck, hasCamera: Bool = false, fileMaterial: String? = nil,
                     loadedMaterial: String? = nil) -> PreflightRow {
        PreflightRow(check, heaterName: { $0 == "extruder" ? "hotend" : $0 }, hasCamera: hasCamera,
                     fileMaterial: fileMaterial, loadedMaterial: loadedMaterial)
    }

    @Test("A passed check reads, with its title and a check mark")
    func passed() {
        let row = row(PreflightCheck(.printerReady, .passed))
        #expect(row.kind == .passed)
        #expect(row.title == "Printer Ready")
        #expect(row.detail == nil)
        #expect(row.symbol == "checkmark.circle.fill")
        #expect(!row.needsTick)
    }

    @Test("A failed check says what's wrong and can't be ticked")
    func failed() {
        let row = row(PreflightCheck(.printerReady, .failed(.busy(.printing))))
        #expect(row.kind == .failed)
        #expect(row.detail == "The printer is printing something else.")
        #expect(row.symbol == "xmark.octagon.fill")
        #expect(!row.needsTick)
    }

    @Test("A warning names the issue and asks for a tick to start anyway")
    func warning() {
        let row = row(PreflightCheck(.heatersIdle, .warning(.heating(["extruder"]))))
        #expect(row.kind == .warning)
        #expect(row.title == "Heaters Off")
        #expect(row.detail == "Already heating: hotend. Tick to start anyway.")
        #expect(row.symbol == "exclamationmark.triangle.fill")
        #expect(row.needsTick)
    }

    @Test("A confirmation is the person's prompt, with a hint that knows about the camera and the material")
    func confirm() {
        let bed = row(PreflightCheck(.bedClear, .confirm, showsWebcam: true), hasCamera: true)
        #expect(bed.kind == .confirm)
        #expect(bed.title == "The bed is clear")
        #expect(bed.detail == "Check the latest picture: nothing on the bed from the last print.")
        #expect(bed.symbol == "hand.raised")
        #expect(bed.needsTick)
        #expect(row(PreflightCheck(.bedClear, .confirm)).detail == "Nothing on the bed from the last print.")

        let filament = PreflightCheck(.filamentLoaded, .confirm)
        #expect(row(filament, fileMaterial: "PETG", loadedMaterial: "PLA").detail == "This file needs PETG.")
        #expect(row(filament, loadedMaterial: "PLA").detail == "Recorded as loaded: PLA.")
        #expect(row(filament).detail == nil)
    }

    @Test("Every state has its own symbol and words")
    func statesDiffer() {
        let rows = [
            row(PreflightCheck(.printerReady, .passed)),
            row(PreflightCheck(.printerReady, .failed(.notConnected))),
            row(PreflightCheck(.material, .warning(.materialUnrecorded(file: "PLA")))),
            row(PreflightCheck(.filamentLoaded, .confirm)),
        ]
        #expect(Set(rows.map(\.symbol)).count == 4)
        #expect(Set(rows.map(\.state)).count == 4)
    }

    @Test("The rows' ticks clear the preflight; a failed check never does")
    func ticksClear() {
        let ready = Preflight(connected: true, snapshot: PrinterSnapshot(firmware: .ready, job: PrintJob(state: .idle)),
                              capabilities: [.webcams])
        var ticked: Set<PreflightCheck.ID> = []
        for check in ready.checks where row(check).needsTick { ticked[contains: check.id] = true }
        #expect(ready.clearance(confirmed: ticked) != nil)
        ticked[contains: .bedClear] = false
        #expect(!ticked.contains(.bedClear))
        #expect(ready.clearance(confirmed: ticked) == nil)

        let busy = Preflight(connected: true, snapshot: PrinterSnapshot(firmware: .ready, job: PrintJob(state: .printing)),
                             capabilities: [])
        let all = Set(PreflightCheck.ID.allCases)
        #expect(busy.checks.contains { row($0).kind == .failed })
        #expect(busy.clearance(confirmed: all) == nil)
    }
}
