// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import PrinterKit
@testable import Forge

@Suite("The temperature sheet")
struct TemperatureTargetTests {
    private let nozzle = Heater(id: "extruder", role: .nozzle(0), name: "extruder", actual: 209, target: 210)

    @Test func checkFillsOnlyForAValidChange() {
        var target = TemperatureTarget(heater: nozzle, units: DisplayUnits(temperature: .celsius))
        #expect(target.isValid)
        #expect(!target.canApply, "unchanged")
        target.displayed = 215
        #expect(target.canApply)
        target.displayed = 300
        #expect(!target.isValid, "past the nozzle's 270 °C")
        #expect(!target.canApply)
        target.displayed = -5
        #expect(!target.isValid)
    }

    @Test func fahrenheitGoesToThePrinterInCelsius() {
        var target = TemperatureTarget(heater: nozzle, units: DisplayUnits(temperature: .fahrenheit))
        #expect(abs(target.displayed - 410) < 0.001)
        #expect(!target.canApply)
        target.displayed = 419
        #expect(target.celsius == 215)
        #expect(target.canApply)
        #expect(target.range.lowerBound.rounded() == 32 && target.range.upperBound.rounded() == 518)
    }

    @Test func presetsByKind() {
        var target = TemperatureTarget(heater: nozzle, units: DisplayUnits(temperature: .celsius))
        #expect(target.presets.map(\.celsius) == [0, 205, 235])
        let off = target.presets[0]
        target.choose(off)
        #expect(target.isChosen(off))
        #expect(target.celsius == 0)
        #expect(target.canApply, "turning it off is a change")
        let bed = Heater(id: "heater_bed", role: .bed, name: "heater_bed", actual: 60, target: nil)
        let bedTarget = TemperatureTarget(heater: bed, units: DisplayUnits(temperature: .celsius))
        #expect(bedTarget.presets.map(\.celsius) == [0, 65, 80])
        #expect(!bedTarget.canApply, "no target is off")
        #expect(bedTarget.maximumCelsius == 120)
        let chamber = Heater(id: "chamber", role: .chamber, name: "chamber", actual: 30, target: 0)
        #expect(TemperatureTarget(heater: chamber, units: DisplayUnits()).presets.map(\.celsius) == [0])
    }

    @Test func heaterTitles() {
        let heaters = [Heater(id: "e0", role: .nozzle(0), name: "extruder"), Heater(id: "e1", role: .nozzle(1), name: "extruder1"),
                       Heater(id: "bed", role: .bed, name: "heater_bed"), Heater(id: "x", role: .other("heater_generic_dryer"), name: "dryer")]
        #expect(heaters.map { $0.title(among: heaters) } == ["Hotend 1", "Hotend 2", "Bed", "Heater Generic Dryer"])
        #expect(heaters[0].title(among: [heaters[0]]) == "Hotend")
    }
}
