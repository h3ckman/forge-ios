// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The standard steps from a reconstructed scan to a mesh a slicer takes (forge
/// `docs/scanning.md`, "Repair and decimate"), split where the person makes choices: the
/// first part (units, repair, decimation) runs once; the base cut and the scale run again
/// whenever the person changes them.
public struct PrintableScan: Sendable {
    /// A few hundred thousand triangles is plenty for a 0.4 mm nozzle (SlicerKit
    /// `docs/on-device.md`); more only slows slicing.
    public static let defaultTriangleBudget = 200_000

    /// The source in its own units.
    public let units: SourceUnits
    public let repairOptions: RepairOptions
    public let triangleBudget: Int
    /// Converted, repaired and within the budget: what the choices apply to.
    public let prepared: Mesh
    public let repairReport: RepairReport
    /// The steps that made `prepared`.
    public let preparation: [MeshOperation]

    public init(source: Mesh, units: SourceUnits, repair: RepairOptions = RepairOptions(), triangleBudget: Int = defaultTriangleBudget) {
        self.units = units
        self.repairOptions = repair
        self.triangleBudget = triangleBudget
        var steps: [MeshOperation] = [.convertUnits(units)]
        let (repaired, report) = source.converted(from: units).repaired(repair)
        steps.append(.repair(repair))
        var mesh = repaired
        if mesh.triangleCount > triangleBudget {
            steps.append(.decimate(targetTriangles: triangleBudget))
            mesh = mesh.decimated(to: triangleBudget)
        }
        prepared = mesh
        repairReport = report
        preparation = steps
    }

    /// Where Forge suggests the base cut.
    public var suggestedCut: Plane { BaseSuggestion.plane(for: prepared) }

    /// The person's choices.
    public struct Choices: Sendable, Hashable {
        public var cut: Plane?
        public var cutIsSuggested: Bool
        public var scale: Double
        public var scaleReference: ScaleReference?

        public init(cut: Plane? = nil, cutIsSuggested: Bool = false, scale: Double = 1, scaleReference: ScaleReference? = nil) {
            self.cut = cut
            self.cutIsSuggested = cutIsSuggested
            self.scale = scale
            self.scaleReference = scaleReference
        }
    }

    /// The steps the choices add after preparation. The repair after the cut closes anything
    /// the cap couldn't (a hole that reached the plane), without dropping pieces.
    public func finishing(_ choices: Choices) -> [MeshOperation] {
        var steps: [MeshOperation] = []
        if let cut = choices.cut {
            steps.append(.planeCut(cut, suggested: choices.cutIsSuggested))
            steps.append(.repair(RepairOptions(weldTolerance: repairOptions.weldTolerance, minimumComponentShare: 0, fillHoles: true)))
        }
        if choices.scale != 1 { steps.append(.scale(factor: choices.scale, reference: choices.scaleReference)) }
        steps.append(.centerOnBed)
        return steps
    }

    /// The finished mesh for these choices.
    public func finished(_ choices: Choices) -> Mesh {
        finishing(choices).reduce(prepared) { $1.apply(to: $0) }
    }

    /// Every step, for the recipe.
    public func operations(_ choices: Choices) -> [MeshOperation] { preparation + finishing(choices) }
}
