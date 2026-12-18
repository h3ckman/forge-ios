// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import LiveActivityShared
import PrinterKit
@testable import Forge

// The rebuilt Settings' new choices (forge-ios#375): Ready to Print, the Live Activity
// switch, and the default material.

private func heaters(nozzle: Double?, bed: Double?, nozzleTarget: Double? = 215, bedTarget: Double? = 60,
                     job: JobState? = nil) -> PrinterSnapshot {
    PrinterSnapshot(
        firmware: .ready,
        heaters: [Heater(id: "e", role: .nozzle(0), name: "extruder", actual: nozzle, target: nozzleTarget),
                  Heater(id: "b", role: .bed, name: "heater_bed", actual: bed, target: bedTarget)],
        job: job.map { PrintJob(state: $0, file: "benchy.gcode") })
}

@Suite("Ready to Print") struct ReadyToPrintTests {
    /// What the detector answers to each snapshot in turn.
    private func answers(_ snapshots: [PrinterSnapshot]) -> [Bool] {
        var detector = ReadyToPrintDetector()
        return snapshots.map { detector.receive($0) }
    }

    @Test("Once, when every heater reaches its target after warming")
    func heatUp() {
        let told = answers([
            heaters(nozzle: 25, bed: 24),
            heaters(nozzle: 150, bed: 59),
            heaters(nozzle: 214, bed: 45),    // the bed is still warming
            heaters(nozzle: 213.5, bed: 58.2),
            heaters(nozzle: 215, bed: 60),    // said once
            heaters(nozzle: 211, bed: 60),    // a dip doesn't start a new heat-up
            heaters(nozzle: 215, bed: 60),
        ])
        #expect(told == [false, false, false, true, false, false, false])
    }

    @Test("Already hot when first seen: nothing to tell")
    func alreadyHot() {
        #expect(answers([heaters(nozzle: 215, bed: 60), heaters(nozzle: 215, bed: 60)]) == [false, false])
    }

    @Test("A new target is a new heat-up")
    func newTarget() {
        let told = answers([
            heaters(nozzle: 100, bed: 40),
            heaters(nozzle: 215, bed: 60),
            heaters(nozzle: 215, bed: 60, nozzleTarget: 240),
            heaters(nozzle: 239, bed: 60, nozzleTarget: 240),
        ])
        #expect(told == [false, true, false, true])
    }

    @Test("Only heaters set above ambient count")
    func ambient() {
        let told = answers([
            heaters(nozzle: 25, bed: 25, nozzleTarget: 0, bedTarget: 0),
            heaters(nozzle: 30, bed: 25, nozzleTarget: 35, bedTarget: 0),    // 35 °C isn't a heat-up
            heaters(nozzle: 100, bed: 25, nozzleTarget: 215, bedTarget: 0),
            heaters(nozzle: 216, bed: 25, nozzleTarget: 215, bedTarget: 0),  // the bed is off: the nozzle alone
        ])
        #expect(told == [false, false, false, true])
    }

    @Test("A print's own heat-up says nothing")
    func duringAJob() {
        #expect(answers([heaters(nozzle: 25, bed: 24, job: .printing), heaters(nozzle: 215, bed: 60, job: .printing)]) == [false, false])
    }

    @Test("Its notice")
    func notice() {
        let notice = PrintNotice.ready(printer: "Ender")
        #expect(notice.kind == .ready && notice.title == "Ready to Print")
        #expect(notice.body == "Ender: nozzle and bed are at temperature.")
        #expect(PrintNotificationKind.ready.settingKey == "notifications.print.ready")
        #expect(!PrintNotificationKind.ready.isTimeSensitive)
    }
}

@Suite("Live Activity switch") @MainActor struct LiveActivitySwitchTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func printing() -> PrinterSnapshot {
        heaters(nozzle: 215, bed: 60, job: .printing)
    }

    @Test("Missing means on")
    func onByDefault() throws {
        let defaults = try #require(UserDefaults(suiteName: "forge.tests.\(UUID().uuidString)"))
        let host = RecordingActivityHost()
        let controller = PrintActivityController(host: host, defaults: defaults)
        controller.update(snapshot: printing(), connected: true, printerName: "Ender", now: now)
        #expect(controller.isActive)
        #expect(host.phases == [.printing])
    }

    @Test("Off: no activity starts")
    func off() throws {
        let defaults = try #require(UserDefaults(suiteName: "forge.tests.\(UUID().uuidString)"))
        defaults.set(false, forKey: PrintActivityController.settingKey)
        let host = RecordingActivityHost()
        let controller = PrintActivityController(host: host, defaults: defaults)
        controller.update(snapshot: printing(), connected: true, printerName: "Ender", now: now)
        #expect(!controller.isActive)
        #expect(host.calls.isEmpty)
    }
}

@Suite("Default material") @MainActor struct DefaultMaterialTests {
    @Test("Settings' material, then the loaded one, then PLA")
    func order() {
        #expect(ProfileMatching.filamentPreferences(defaultMaterial: "PETG", loaded: "ABS").last == "petg")
        #expect(ProfileMatching.filamentPreferences(defaultMaterial: nil, loaded: "ABS").last == "abs")
        #expect(ProfileMatching.filamentPreferences(defaultMaterial: "", loaded: "ASA").last == "asa")
        #expect(ProfileMatching.filamentPreferences(defaultMaterial: nil, loaded: nil).last == "pla")
        #expect(ProfileMatching.filamentPreferences(defaultMaterial: nil, loaded: "").last == "pla")
    }

    @Test("A new plate starts with Settings' material over the loaded one")
    func selection() throws {
        let record = SlicingTests.record(model: "Ender-3 Pro", material: "PLA")
        let chosen = try #require(ProfileMatching.selection(in: SlicingTests.orcaLike, record: record, defaultMaterial: "TPU"))
        #expect(chosen.filament == "Generic TPU @System")
        let loaded = try #require(ProfileMatching.selection(in: SlicingTests.orcaLike, record: record, defaultMaterial: nil))
        #expect(loaded.filament == "Generic PLA @System")
        let kept = try #require(ProfileMatching.selection(in: SlicingTests.orcaLike, record: record, keeping: loaded, defaultMaterial: "TPU"))
        #expect(kept.filament == "Generic PLA @System", "a choice already made stays")
    }
}
