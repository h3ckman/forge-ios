// SPDX-License-Identifier: MPL-2.0
import Foundation
import Sampo3DFormats
import Sampo3DGeometry
#if canImport(USDKit)
import USDKit
#endif

/// Reads a reconstructed model (USDZ from Object Capture or the Mac helper) with Sampo3D's
/// reader, in the file's own numbers, and says what those units are (forge D-15: convert at the
/// edges, once). The numbers stay unconverted (`ViewportReadOptions.unconverted`) because the
/// scan's recipe starts with `convertUnits`; the units and up axis come from the USD stage
/// through USDKit, so they're read, not assumed.
public enum ScanReading {
    public enum ReadError: Error, Equatable, LocalizedError {
        case unreadable
        case noTriangles

        public var errorDescription: String? {
            switch self {
            case .unreadable: "The model file couldn’t be read."
            case .noTriangles: "The model has no surface to print."
            }
        }
    }

    /// A model as read.
    public struct Model: Sendable {
        /// In the file's own units and axes, every node's transform applied.
        public var mesh: ViewportMesh
        public var units: SourceUnits
        /// `false` when the file didn't say (or USDKit isn't available) and Object Capture's
        /// meters, Y up, were used.
        public var unitsStated: Bool
    }

    public static func read(_ url: URL) throws -> Model {
        let mesh: ViewportMesh
        do {
            mesh = try ViewportMesh(contentsOf: url, options: .unconverted)
        } catch ViewportFormatError.empty {
            throw ReadError.noTriangles
        } catch is ViewportFormatError {
            throw ReadError.unreadable
        }
        guard mesh.triangleCount > 0 else { throw mesh.parts.isEmpty ? ReadError.unreadable : ReadError.noTriangles }
        let (units, stated) = Self.units(of: url)
        return Model(mesh: mesh, units: units, unitsStated: stated)
    }

    /// The stage's `metersPerUnit` and `upAxis`. USD's own fallback is centimeters, Y up, when
    /// a stage authors neither; Object Capture authors both (meters, Y up).
    static func units(of url: URL) -> (SourceUnits, Bool) {
        #if canImport(USDKit)
        if #available(iOS 27, macOS 27, *), let stage = try? USDStage.open(url) {
            let axis: SourceUnits.UpAxis = stage.upAxis.string.uppercased() == "Z" ? .z : .y
            let meters = stage.hasAuthoredMetersPerUnit ? stage.metersPerUnit : SourceUnits.usdFallback.metersPerUnit
            return (SourceUnits(metersPerUnit: meters, upAxis: axis), true)
        }
        #endif
        return (.objectCapture, false)
    }
}
