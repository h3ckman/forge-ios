// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import ModelViewer

/// wgpu draws the plate on every install; RealityKit only when the Developer switch asks (forge D-56).
@Suite("Plate renderer") struct PlateRendererTests {
    private func defaults() -> UserDefaults {
        let name = "PlateRendererTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func freshInstallDrawsWithWGPU() {
        #expect(PlateRenderer.current(in: defaults()) == .wgpu)
    }

    @Test func oldPickerChoiceMovesToWGPU() {
        for old in ["realityKit", "wgpu"] {
            let defaults = defaults()
            defaults.set(old, forKey: PlateRenderer.pickerKey)
            PlateRenderer.removeOldChoice(from: defaults)
            #expect(defaults.object(forKey: PlateRenderer.pickerKey) == nil)
            #expect(PlateRenderer.current(in: defaults) == .wgpu)
        }
    }

    @Test func fallbackSwitchPicksRealityKit() {
        let defaults = defaults()
        defaults.set(true, forKey: PlateRenderer.usesRealityKitKey)
        PlateRenderer.removeOldChoice(from: defaults)
        #expect(PlateRenderer.current(in: defaults) == .realityKit)
    }
}
