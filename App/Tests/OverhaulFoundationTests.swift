// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ForgeUI
import Testing
import PrinterKit
@testable import Forge

@Suite("The overhaul's foundation")
struct OverhaulFoundationTests {
    /// A switch that names no issue could outlive its ship (forge D-67).
    @Test func everySwitchNamesItsIssue() {
        for overhaulSwitch in OverhaulSwitch.allCases {
            #expect(overhaulSwitch.rawValue.hasPrefix("overhaul."), "\(overhaulSwitch) is a UserDefaults key under overhaul.")
            #expect(overhaulSwitch.issue.contains("h3ckman/"), "\(overhaulSwitch) names the issue that removes it")
            #expect(overhaulSwitch.issue.split(separator: "#").last.flatMap { Int($0) } != nil)
        }
    }

    @Test func readingsKeepOneASecondForAMinute() {
        var readings = HeaterReadings()
        let start = Date(timeIntervalSince1970: 1_765_000_000)
        let nozzle = Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 200, target: 215)
        readings.record([nozzle], at: start)
        readings.record([Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 999)], at: start.addingTimeInterval(0.4))
        #expect(readings.readings(of: "extruder") == [200], "a second reading within the second is dropped")
        for second in 1...70 {
            readings.record([Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: Double(second))],
                            at: start.addingTimeInterval(Double(second)))
        }
        let kept = readings.readings(of: "extruder")
        #expect(kept.count == HeaterReadings.capacity)
        #expect(kept.first == 11 && kept.last == 70, "oldest first, the last minute only")
        #expect(readings.readings(of: "heater_bed").isEmpty)
    }

    @Test func aPrintersLookRoundTripsThroughItsRecord() {
        let picked = PersonalTouch.suggested(for: "Workshop").recolored(.teal).withSymbol("cube.fill")
        let record = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "workshop.local"),
                                   look: picked.look)
        #expect(record.touch == picked)
    }

    @Test func noLookFollowsTheName() {
        let record = PrinterRecord(name: "Ender", connection: .init(connector: .moonraker, address: "ender.local"))
        #expect(record.touch == PersonalTouch.suggested(for: "Ender"))
        let unknown = PrinterRecord(name: "Ender", connection: .init(connector: .moonraker, address: "ender.local"),
                                    look: PrinterRecord.Look(color: "ultraviolet", symbol: nil, hero: "hologram"))
        #expect(unknown.touch == PersonalTouch.suggested(for: "Ender"), "names this version doesn't know fall back to the name's look")
    }

    @Test func unitsConvertBothWays() {
        let us = Locale(identifier: "en_US")
        let fahrenheit = DisplayUnits(temperature: .fahrenheit, length: .inches, locale: us)
        #expect(fahrenheit.displayed(celsius: 100).rounded() == 212)
        #expect(fahrenheit.celsius(fromDisplayed: 212).rounded() == 100)
        #expect(fahrenheit.temperature(215).contains("419"))
        #expect(fahrenheit.length(25.4).contains("1"))
        let celsius = DisplayUnits(temperature: .celsius, length: .millimeters, locale: us)
        #expect(celsius.temperature(215).contains("215"))
        #expect(celsius.length(20).contains("20"))
        #expect(DisplayUnits(temperature: .automatic, length: .automatic, locale: Locale(identifier: "de_DE")).lengthUnit == .millimeters)
        #expect(DisplayUnits(temperature: .automatic, length: .automatic, locale: us).lengthUnit == .inches)
    }
}
