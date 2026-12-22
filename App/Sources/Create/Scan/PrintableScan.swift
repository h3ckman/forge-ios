// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import Sampo3DGeometry

/// The steps from a reconstructed scan to a mesh a slicer takes (forge `docs/scanning.md`,
/// "Repair and decimate"), each one Sampo3D's geometry core, split where the person makes
/// choices: the preparation (units, repair, decimation) runs once; the base cut and the scale run
/// again whenever the person changes them. The steps are what the scan's recipe records, so the
/// recipe replays them on the scan as read.
struct PrintableScan: Sendable {
    /// A few hundred thousand triangles is plenty for a 0.4 mm nozzle (SlicerKit
    /// `docs/on-device.md`); more only slows slicing.
    static let defaultTriangleBudget = 200_000

    /// The source in its own units.
    let units: SourceUnits
    let repairOptions: RepairOptions
    let triangleBudget: Int
    /// Converted, repaired and within the budget: what the choices apply to.
    let prepared: ViewportMesh
    let repairReport: RepairReport
    /// The steps that made `prepared`.
    let preparation: [MeshOperation]
    /// Where Thingforge suggests the base cut, just above what the scan stood on.
    let suggestedCut: MeshPlane

    /// Prepares `source`, read in its own numbers (`ViewportReadOptions.unconverted`): converts
    /// it to millimeters, Z up, repairs it, and decimates it to `triangleBudget`, off the main
    /// actor (SWIFT-3).
    @concurrent static func prepare(_ source: ViewportMesh, units: SourceUnits, repair: RepairOptions = RepairOptions(),
                        triangleBudget: Int = defaultTriangleBudget) async throws -> PrintableScan {
        var steps: [MeshOperation] = [.convertUnits(units)]
        let (repaired, report) = try await source.converted(from: units).repaired(repair)
        steps.append(.repair(repair))
        var mesh = repaired
        if mesh.triangleCount > triangleBudget {
            steps.append(.decimate(targetTriangles: triangleBudget))
            mesh = try await mesh.decimated(to: triangleBudget)
        }
        return PrintableScan(units: units, repairOptions: repair, triangleBudget: triangleBudget, prepared: mesh,
                             repairReport: report, preparation: steps, suggestedCut: try await mesh.suggestedBase())
    }

    /// The person's choices.
    struct Choices: Sendable, Hashable {
        var cut: MeshPlane?
        var cutIsSuggested = false
        var scale = 1.0
        var scaleReference: ScaleReference?
    }

    /// The size the person asked for: millimeters along an axis, and where that number came from.
    struct SizeTarget: Sendable, Hashable {
        var millimeters: Double
        var axis: MeshAxis
        var reference: ScaleReference
    }

    /// The steps the choices add after preparation. The repair after the cut closes anything
    /// the cap couldn't (a hole that reached the plane), without dropping pieces.
    func finishing(_ choices: Choices) -> [MeshOperation] {
        var steps: [MeshOperation] = []
        if let cut = choices.cut {
            steps.append(.planeCut(cut, suggested: choices.cutIsSuggested))
            steps.append(.repair(afterCut))
        }
        if choices.scale != 1 { steps.append(.scale(factor: choices.scale, reference: choices.scaleReference)) }
        steps.append(.centerOnBed)
        return steps
    }

    /// Every step, for the recipe.
    func operations(_ choices: Choices) -> [MeshOperation] { preparation + finishing(choices) }

    /// The finished mesh for a cut and a size, its health, and the choices that made it: the
    /// scale that gives `size` is found on the cut mesh, before it's centered. Off the main actor
    /// (SWIFT-3): the core's synchronous steps take a while on a full scan.
    @concurrent func finished(cut: MeshPlane?, cutIsSuggested: Bool, size: SizeTarget?) async throws
        -> (mesh: ViewportMesh, health: MeshHealth, choices: Choices) {
        var choices = Choices(cut: cut, cutIsSuggested: cut != nil && cutIsSuggested)
        var mesh = prepared
        if let cut {
            mesh = try await mesh.cut(by: cut).mesh
            mesh = try await mesh.repaired(afterCut).mesh
        }
        if let size, let factor = try mesh.scaleFactor(toMatch: size.millimeters, along: size.axis), factor != 1 {
            choices.scale = factor
            choices.scaleReference = size.reference
            mesh = try mesh.scaled(by: factor)
        }
        let centered = try mesh.centeredOnBed()
        return (centered, try centered.health, choices)
    }

    /// The repair after a cut: welds and fills like the first, and keeps every piece.
    private var afterCut: RepairOptions {
        RepairOptions(weldTolerance: repairOptions.weldTolerance, minimumComponentShare: 0, fillHoles: true)
    }
}

extension ViewportMesh {
    /// The size of the bounding box, millimeters along X, Y and Z; nil with no triangles.
    var size: SIMD3<Float>? { bounds.map { $0.max - $0.min } }
}
