// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// What draws the plate canvas (forge D-56): ViewportKit's wgpu renderer, or RealityKit when
/// Settings › Developer › Use RealityKit plate is on, to compare the two or to recover.
public enum PlateRenderer: String, CaseIterable, Sendable, Identifiable {
    case wgpu
    case realityKit

    public var id: Self { self }

    /// The `UserDefaults` key for the RealityKit fallback (a `Bool`, off by default).
    public static let usesRealityKitKey = "plateUsesRealityKit"
    /// The `UserDefaults` key for showing frame times over a wgpu plate.
    public static let frameTimesKey = "plateRendererFrameTimes"
    /// Where the Developer picker kept its choice while RealityKit was the default. A stored
    /// "realityKit" there was the old default rather than a choice, so it isn't carried over.
    static let pickerKey = "plateRenderer"

    public init(usesRealityKit: Bool) {
        self = usesRealityKit ? .realityKit : .wgpu
    }

    /// The renderer `defaults` picks.
    public static func current(in defaults: UserDefaults = .standard) -> PlateRenderer {
        PlateRenderer(usesRealityKit: defaults.bool(forKey: usesRealityKitKey))
    }

    /// Forgets the old picker's choice, so every install draws with wgpu (forge D-56).
    public static func removeOldChoice(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: pickerKey)
    }
}

#if os(iOS)
import SwiftUI

extension EnvironmentValues {
    /// Draws the plate with wgpu: `ModelViewerWGPU`'s `WGPUPlate.view`, set by the app.
    /// Without it the plate draws with RealityKit.
    @Entry public var wgpuPlateView: (@MainActor (PlateEditor, _ showsFrameTimes: Bool) -> AnyView)?
}
#endif
