// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DGeometry

/// What *Make It* can do with the capture as it stands: make a part, or what's missing first.
/// The sizes come from the capture's best readings; whether they can make the part is the
/// generator's own check (`Generators.check`).
struct PartPlan: Equatable {
    /// The walls the holder and the box get from their generators' defaults, in millimeters,
    /// which the camera's overall size loses to find their inside.
    static let wall = 2.0

    var shape: PartShape?
    /// Millimeters by prompt id, from the capture's best readings.
    var values: [String: Double] = [:]
    /// The dimensions still needed.
    var missing: [DimensionPrompt] = []
    /// The generator's errors and warnings for these values, once nothing is missing.
    var findings: [GeneratorFinding] = []

    var isReady: Bool { shape != nil && missing.isEmpty && !findings.contains(where: \.isError) }

    init(shape: PartShape? = nil, values: [String: Double] = [:], missing: [DimensionPrompt] = [], findings: [GeneratorFinding] = []) {
        self.shape = shape
        self.values = values
        self.missing = missing
        self.findings = findings
    }

    /// The plan for the capture: its chosen shape (else the description's), and each of the
    /// shape's dimensions from the capture's readings.
    @MainActor init(for session: CaptureSession) {
        self.init(shape: session.partShape ?? PartShape.matching(session.description))
        guard let shape else { return }
        for prompt in shape.prompts {
            if let value = Self.value(prompt, in: session) {
                values[prompt.id] = value
            } else {
                missing.append(prompt)
            }
        }
        if missing.isEmpty { findings = Generators.check(shape.generatorID, values: generatorValues) }
    }

    /// The best reading for `prompt`, or for the overall size it can stand in for: *Use* on the
    /// camera gives width, depth and height, which size any of the shapes.
    @MainActor static func value(_ prompt: DimensionPrompt, in session: CaptureSession) -> Double? {
        func reading(_ p: DimensionPrompt) -> Double? {
            session.record.dimensions.first {
                $0.prompt == p.id || $0.label.caseInsensitiveCompare(p.label) == .orderedSame
            }?.best?.valueMM
        }
        if let own = reading(prompt) { return own }
        switch prompt {
        case .outerDiameter: return reading(.width)
        case .holdsWidth: return reading(.width).map { $0 - 2 * wall }
        case .insideSize: return reading(.width).map { $0 - 2 * wall }
        case .insideDepth: return reading(.depth).map { $0 - 2 * wall }
        case .insideHeight: return reading(.height).map { $0 - wall }
        default: return nil
        }
    }

    /// The generator's values for the sizes.
    var generatorValues: GeneratorValues { shape?.generatorValues(values) ?? [:] }

    /// Why these sizes can't make the part, in the person's units: the generator's first error.
    func problem(units: DisplayUnits) -> String? {
        guard let shape, let finding = findings.first(where: \.isError) else { return nil }
        let field = Generators.manifest(shape.generatorID).flatMap { manifest in
            GeneratorForm(manifest: manifest).fields.first { finding.settings.contains($0.id) }
        }
        return GeneratorFindingMessage.text(for: finding, field: field, units: units)
    }

    /// The reason Make It can't go yet, in a sentence; `nil` when it can.
    func blocker(units: DisplayUnits) -> String? {
        guard let shape else {
            return String(localized: "Choose what to make: a spacer, a round holder, a box with a lid or a block.")
        }
        if !missing.isEmpty {
            let names = missing.map { $0.label.lowercased() }.formatted(.list(type: .and))
            return String(localized: "Add the \(names) to make the \(shape.title.lowercased()).")
        }
        return problem(units: units)
    }

    /// Builds the part with its generator on `context`'s printer.
    func build(context: GeneratorContext = GeneratorContext()) async throws -> (GeneratorResult, GeneratorManifest) {
        guard let shape, isReady else { throw MakeError.notReady }
        guard let manifest = Generators.manifest(shape.generatorID) else { throw MakeError.noGenerator(shape.generatorID) }
        return (try await Generators.build(shape.generatorID, values: generatorValues, context: context), manifest)
    }

    enum MakeError: LocalizedError, Equatable {
        case notReady
        case noGenerator(String)

        var errorDescription: String? {
            switch self {
            case .notReady:
                String(localized: "Add the sizes the part needs first.", table: "Create", comment: "Make It: the part isn't ready to make")
            case .noGenerator(let id):
                String(localized: "This version of Thingforge has no generator “\(id)”.", table: "Create",
                       comment: "Create: a generator asked for by an id the app doesn't have")
            }
        }
    }
}
