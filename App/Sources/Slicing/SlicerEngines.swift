// SPDX-License-Identifier: AGPL-3.0-only
import SlicerKit
import SlicerKitOrca

/// The slicing engines the app links. The only file that names an engine: everything else
/// sees `any SlicingEngine` or `any PlateSlicing` (forge D-27).
enum SlicerEngines {
    /// OrcaSlicer, the default (and so far only) engine.
    static let orca: any SlicingEngine = OrcaSlicerEngine()

    /// The slicer the Workspace uses unless a test or preview passes another.
    static let `default`: any PlateSlicing = EngineSlicer(engine: orca)

    /// The check G-code passes before it's sent; nil until SlicerKit publishes `GCodeGuard`
    /// (it's on SlicerKit's main branch, not in 0.0.1).
    static let checker: (any GCodeChecking)? = nil
}
