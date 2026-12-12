// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// What draws the plate canvas (forge D-56). RealityKit stays the default until the wgpu
/// renderer passes its device check (forge-ios docs/plate-wgpu-device-gate.md); Settings ›
/// Developer switches it.
public enum PlateRenderer: String, CaseIterable, Sendable, Identifiable {
    case realityKit
    case wgpu

    public var id: Self { self }

    /// The `UserDefaults` key the choice is stored under.
    public static let defaultsKey = "plateRenderer"
    /// The `UserDefaults` key for showing frame times over a wgpu plate.
    public static let frameTimesKey = "plateRendererFrameTimes"

}

#if os(iOS)
import SwiftUI

extension EnvironmentValues {
    /// Draws the plate with wgpu when Settings › Developer picks it: `ModelViewerWGPU`'s
    /// `WGPUPlate.view`, set by the app. Without it the plate always draws with RealityKit.
    @Entry public var wgpuPlateView: (@MainActor (PlateEditor, _ showsFrameTimes: Bool) -> AnyView)?
}
#endif
