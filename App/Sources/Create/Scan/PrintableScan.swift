// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import Sampo3DGeometry

/// The steps from a reconstructed scan to a mesh a slicer takes (forge `docs/scanning.md`,
/// "Repair and decimate"), split where the person makes choices: the preparation (units, repair,
/// decimation) runs once; the base cut and the scale run again whenever the person changes them.
/// Both run as the steps the scan's recipe records, through the core's `MeshRecipe.apply`, so the
/// saved recipe replayed on the scan as read rebuilds the saved model.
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
    /// actor (SWIFT-3). The repair runs once on its own for its report and the triangle count,
    /// which decide the steps; the prepared mesh is those steps run as a recipe. Running the
    /// steps one by one instead would save that second repair, but rounds to `Float` between
    /// them, and a decimated scan's recipe would then rebuild a different mesh.
    @concurrent static func prepare(_ source: ViewportMesh, units: SourceUnits, repair: RepairOptions = RepairOptions(),
                                    triangleBudget: Int = defaultTriangleBudget) async throws -> PrintableScan {
        let (repaired, report) = try await source.converted(from: units).repaired(repair)
        var steps: [MeshOperation] = [.convertUnits(units), .repair(repair)]
        if repaired.triangleCount > triangleBudget { steps.append(.decimate(targetTriangles: triangleBudget)) }
        let prepared = try await run(steps, on: source)
        return PrintableScan(units: units, repairOptions: repair, triangleBudget: triangleBudget, prepared: prepared,
                             repairReport: report, preparation: steps, suggestedCut: try await prepared.suggestedBase())
    }

    /// Runs `steps` on `mesh` in the core, as a saved recipe replays them.
    @concurrent static func run(_ steps: [MeshOperation], on mesh: ViewportMesh) async throws -> ViewportMesh {
        let recipe = MeshRecipe(source: .init(file: "", capture: "", detail: "", reconstructedOn: ""), operations: steps,
                                provenance: .init(title: "", application: "", source: ""))
        return try await recipe.apply(to: mesh)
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

    /// The finished mesh for a cut and a size, its health, and the choices that made it, run as
    /// `finishing(choices)` so the recipe holds exactly the steps that made it. The scale that
    /// gives `size` is found on the mesh finished without one (cut and centered, the same size).
    /// Off the main actor (SWIFT-3).
    @concurrent func finished(cut: MeshPlane?, cutIsSuggested: Bool, size: SizeTarget?) async throws
        -> (mesh: ViewportMesh, health: MeshHealth, choices: Choices) {
        var choices = Choices(cut: cut, cutIsSuggested: cut != nil && cutIsSuggested)
        var mesh = try await Self.run(finishing(choices), on: prepared)
        if let size, let factor = try mesh.scaleFactor(toMatch: size.millimeters, along: size.axis), factor != 1 {
            choices.scale = factor
            choices.scaleReference = size.reference
            mesh = try await Self.run(finishing(choices), on: prepared)
        }
        return (mesh, try mesh.health, choices)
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
