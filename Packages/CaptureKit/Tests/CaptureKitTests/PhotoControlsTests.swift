// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import CaptureKit

/// Scan's lenses, macro and the session setup behind them (docs/plans/create-camera.md, E4).
@Suite("Scan's lenses and macro")
@MainActor
struct PhotoControlsTests {
    @Test func aProPhoneOffersMacroOneTwoAndFive() {
        #expect(PhotoLensHardware.proWithLiDAR.lenses == [.macro, .wide, .zoom(2), .zoom(5)])
    }

    @Test func aThreeTimesTelephotoShowsAsThree() {
        let hardware = PhotoLensHardware(virtual: .triple, switchOverZoomFactors: [2, 6], maxZoomFactor: 30)
        #expect(hardware.lenses == [.macro, .wide, .zoom(2), .zoom(3)])
    }

    @Test func aDualWidePhoneHasNoTelephoto() {
        #expect(PhotoLensHardware.dualWide.lenses == [.macro, .wide, .zoom(2)])
    }

    @Test func aWideAndTelephotoPhoneHasNoMacro() {
        let hardware = PhotoLensHardware(virtual: .dual, switchOverZoomFactors: [2], maxZoomFactor: 10)
        #expect(hardware.lenses == [.wide, .zoom(2)])
    }

    @Test func oneCameraOffersOnlyOneTimes() {
        #expect(PhotoLensHardware.wideOnly.lenses == [.wide])
    }

    /// 1× on a LiDAR phone runs the LiDAR camera, so every photo carries depth.
    @Test func oneTimesOnLiDARKeepsDepth() {
        let setup = PhotoLensHardware.proWithLiDAR.setup(for: .wide)
        #expect(setup == PhotoDeviceSetup(device: .lidarDepth, zoomFactor: 1, automaticSwitching: false, depth: true))
    }

    /// Macro, 2× and 5× run the virtual camera, which switches lenses by itself; the zoom
    /// factor counts from the ultra-wide.
    @Test func otherLensesRunTheVirtualCamera() {
        let hardware = PhotoLensHardware.proWithLiDAR
        #expect(hardware.setup(for: .macro) == PhotoDeviceSetup(device: .virtual, zoomFactor: 2, automaticSwitching: true, depth: false))
        #expect(hardware.setup(for: .zoom(2)).zoomFactor == 4)
        #expect(hardware.setup(for: .zoom(5)).zoomFactor == 10)
        #expect(hardware.setup(for: .wide, autoMacro: true).device == .virtual)
    }

    @Test func withoutLiDAROneTimesSwitchesByItself() {
        let setup = PhotoLensHardware.dualWide.setup(for: .wide)
        #expect(setup == PhotoDeviceSetup(device: .virtual, zoomFactor: 2, automaticSwitching: true, depth: false))
        #expect(PhotoLensHardware.wideOnly.setup(for: .wide).device == .wide)
    }

    @Test func zoomNeverPassesTheMaximum() {
        let hardware = PhotoLensHardware(virtual: .triple, switchOverZoomFactors: [2, 10], maxZoomFactor: 8)
        #expect(hardware.setup(for: .zoom(5)).zoomFactor == 8)
    }

    // MARK: Auto macro on the LiDAR camera

    @Test func closerThanFocusForThreeReadingsGoesToMacro() {
        var macro = AutoMacro()
        let r1 = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        #expect(!r1)
        let r2 = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        #expect(!r2)
        let r3 = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        #expect(r3)
        #expect(macro.engaged)
        let r4 = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        #expect(!r4, "already engaged")
    }

    @Test func aFarReadingOrNoDepthStartsTheCountOver() {
        var macro = AutoMacro()
        _ = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        _ = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        let r5 = macro.depthReading(meters: nil, minimumFocusDistance: 0.2)
        #expect(!r5)
        let r6 = macro.depthReading(meters: 0.1, minimumFocusDistance: 0.2)
        #expect(!r6)
        let r7 = macro.depthReading(meters: 0.19, minimumFocusDistance: 0.2)
        #expect(!r7, "inside the margin")
        #expect(!macro.engaged)
    }

    @Test func backOnTheWideLensForASecondAndAHalfReturnsToLiDAR() {
        var macro = AutoMacro()
        for _ in 0..<3 { _ = macro.depthReading(meters: 0.05, minimumFocusDistance: 0.2) }
        let r8 = macro.activeLens(isUltraWide: true, at: 10)
        #expect(!r8)
        let r9 = macro.activeLens(isUltraWide: false, at: 11)
        #expect(!r9)
        let r10 = macro.activeLens(isUltraWide: true, at: 12)
        #expect(!r10, "close again")
        let r11 = macro.activeLens(isUltraWide: false, at: 13)
        #expect(!r11)
        let r12 = macro.activeLens(isUltraWide: false, at: 14.6)
        #expect(r12)
        #expect(!macro.engaged)
    }

    @Test func notEngagedIgnoresTheActiveLens() {
        var macro = AutoMacro()
        let r13 = macro.activeLens(isUltraWide: false, at: 0)
        #expect(!r13)
        let r14 = macro.activeLens(isUltraWide: false, at: 100)
        #expect(!r14)
    }

    // MARK: The shared state

    @Test func selectingALensTellsTheEngineOnce() {
        let controls = PhotoControls(hardware: .proWithLiDAR)
        var chosen: [PhotoLens] = []
        controls.onSelect = { chosen.append($0) }
        #expect(controls.selected == .wide)
        #expect(controls.carriesDepth)
        controls.select(.zoom(5))
        controls.select(.zoom(5))
        controls.select(.zoom(7))
        #expect(chosen == [.zoom(5)])
        #expect(controls.selected == .zoom(5))
    }

    @Test func fewerLensesFallBackToOneTimes() {
        let controls = PhotoControls(lenses: [.macro, .wide, .zoom(5)], selected: .zoom(5))
        controls.update(lenses: [.wide])
        #expect(controls.selected == .wide)
    }

    @Test func enginesWithoutLensesHaveNoControls() {
        let camera = LiveCamera(engine: FakeCameraEngine())
        #expect(camera.photoControls == nil)
        #expect(!camera.focus(at: .zero))
    }
}

@Suite("Camera pressure")
struct CameraPressureTests {
    @Test func captureLevelsMap() {
        #expect(CameraPressure(captureLevel: "nominal", factors: 0).level == .nominal)
        #expect(CameraPressure(captureLevel: "fair", factors: 1).level == .fair)
        #expect(CameraPressure(captureLevel: "serious", factors: 1).level == .serious)
        #expect(CameraPressure(captureLevel: "critical", factors: 1).level == .critical)
        #expect(CameraPressure(captureLevel: "shutdown", factors: 1).level == .critical)
    }

    @Test func thermalStatesMap() {
        #expect(CameraPressure(thermalState: .nominal) == .nominal)
        #expect(CameraPressure(thermalState: .serious) == CameraPressure(level: .serious, factors: .systemTemperature))
        #expect(CameraPressure(thermalState: .critical).hint == .phoneWarm)
    }

    @Test func fairPassesUnnoticed() {
        #expect(CameraPressure(level: .fair, factors: .systemTemperature).hint == nil)
    }

    @Test func heatSaysThePhoneIsWarm() {
        for factor: CameraPressure.Factors in [.systemTemperature, .cameraTemperature, .depthModuleTemperature, [.batteryStress, .systemTemperature]] {
            #expect(CameraPressure(level: .serious, factors: factor).hint == .phoneWarm)
        }
    }

    /// iOS 27's battery stress (bit 4) and peak power alone are about the battery, not heat.
    @Test func batteryAloneSaysTheBattery() {
        #expect(CameraPressure(captureLevel: "serious", factors: 1 << 4).hint == .batteryStrained)
        #expect(CameraPressure(level: .critical, factors: .peakPower).hint == .batteryStrained)
    }

    @Test func theConditionsCarryThePressure() {
        var conditions = CaptureConditions(light: .dark, centerDistance: 0.05)
        conditions.pressure = CameraPressure(level: .serious, factors: .systemTemperature)
        #expect(conditions.pressure.hint == .phoneWarm)
        #expect(conditions.hints == [.moreLight, .moveBack])
    }

    /// Readings carry it from the engine to `LiveCamera.conditions`.
    @Test @MainActor func aReadingSetsThePressure() async {
        let engine = FakeCameraEngine()
        let camera = LiveCamera(engine: engine)
        engine.onReading?(CameraReading(pressure: CameraPressure(level: .critical, factors: .batteryStress)))
        #expect(camera.conditions.pressure.hint == .batteryStrained)
    }
}
