// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Forge
@testable import LiveActivityShared

/// Pictures that show a time read a fixed clock in tests, so they don't change with the hour or
/// the second: printer health's "Checked …" line and the Lock Screen's countdown, like the
/// dashboard's `\.printerClockNow`.
@Suite("Fixed clocks", .serialized) @MainActor struct FixedClockTests {
    /// 2026-12-11, 09:40 UTC.
    nonisolated static let now = Date(timeIntervalSince1970: 1_796_982_000)
    static let utc = TimeZone(identifier: "UTC")!

    @Test("Printer health's check time is the doctor's clock, in the given time zone")
    func healthChecked() async throws {
        let store = await PrinterStore.doctorPreview(now: { Self.now })
        let diagnosis = try #require(store.doctor.diagnosis)
        #expect(diagnosis.generatedAt == Self.now)
        #expect(PrinterHealthPageView.checked(diagnosis, timeZone: Self.utc).contains("9:40"))
    }

    @Test("The Lock Screen's countdown draws the same a second later")
    func lockScreenHoldsStill() async throws {
        let state = PrintActivityState(phase: .printing, progress: 0.42, layer: 57, layerCount: 140,
                                       endsAt: Self.now.addingTimeInterval(5_400).timeIntervalSince1970)
        let attributes = PrintActivityAttributes(info: PrintActivityInfo(printerName: "Ender 3 Pro", file: "vase.gcode"))
        let view = PrintActivityLockScreenView(attributes: attributes, state: state)
            .environment(\.printActivityNow, Self.now)
            .environment(\.timeZone, Self.utc)
        let first = try await AppSnapshot.render(view, in: .compact)
        try await Task.sleep(for: .milliseconds(1_200))
        let second = try await AppSnapshot.render(view, in: .compact)
        #expect(Snapshot.mismatch(first, second, comparison: .strict) == nil)
    }

    @Test("The temperature chart's readings follow the store's clock, so a fixed one keeps one")
    func readingsFollowTheStoresClock() async throws {
        let store = PrinterStore()
        store.clock = { Self.now }
        store.attach(DemoPrinter(clock: { Self.now }), address: "")
        for _ in 0..<100 where store.readings.readings(of: "extruder").isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        // The demo printer publishes every second; with the clock still, none of them is a second later.
        try await Task.sleep(for: .milliseconds(2_500))
        #expect(store.readings.readings(of: "extruder").count == 1)
    }

    @Test("A fixed clock's countdown reads the time left, as the live one would at that moment")
    func frozenCountdownReadsTheTimeLeft() {
        #expect(PrintActivityAnswerView.frozenCountdown(from: Self.now, to: Self.now.addingTimeInterval(5_400)) == "1:30:00")
        #expect(PrintActivityAnswerView.frozenCountdown(from: Self.now, to: Self.now.addingTimeInterval(65)) == "1:05")
    }
}
