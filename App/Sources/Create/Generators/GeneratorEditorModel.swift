// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import Sampo3DGeometry

/// One generator's editor (forge D-61): the form its manifest declares, the values being edited
/// (the manifest's units: millimeters for lengths), the core's findings for them, and a build
/// kept for the values as they stand, so the summary shows its size and Make uses it. Every
/// change checks again after a short pause, cancelling the check and build it replaces.
@MainActor @Observable
final class GeneratorEditorModel: Identifiable {
    /// Where the editor is.
    enum Phase: Equatable {
        case editing
        /// Make was tapped: the build is finishing and the model being saved.
        case making
    }

    let id = UUID()
    let manifest: GeneratorManifest
    let form: GeneratorForm
    /// The printer and preferences the core fills defaults from and checks against.
    let context: GeneratorContext
    private(set) var values: GeneratorValues
    /// The core's errors and warnings for `values`, once checked.
    private(set) var findings: [GeneratorFinding] = []
    /// The build for `values` as they stand; `nil` while checking, or when they can't build.
    private(set) var preview: GeneratorResult?
    private(set) var phase = Phase.editing
    /// Why Make failed, for the alert.
    var errorMessage: String?
    /// The values the findings and preview are for.
    @ObservationIgnored private var checkedValues: GeneratorValues?
    @ObservationIgnored private var checking: Task<Void, Never>?
    /// The pause after a change before checking, so typing doesn't build every letter.
    @ObservationIgnored var pause = Duration.milliseconds(150)

    init(manifest: GeneratorManifest, context: GeneratorContext = GeneratorContext(), values: GeneratorValues? = nil) {
        self.manifest = manifest
        form = GeneratorForm(manifest: manifest)
        self.context = context
        self.values = values ?? form.defaults
        refresh(after: .zero)
    }

    // MARK: Values

    /// A text or choice setting's value, for its control.
    subscript(string field: GeneratorField) -> String {
        get { values[field.id]?.string ?? "" }
        set { set(.string(newValue), for: field) }
    }

    /// A Boolean setting's value, for its toggle.
    subscript(bool field: GeneratorField) -> Bool {
        get { values[field.id]?.bool ?? false }
        set { set(.bool(newValue), for: field) }
    }

    /// A number setting's value in the unit it shows in: `millimetersPerUnit` is 25.4 for a
    /// length shown in inches, 1 otherwise. Setting it keeps it within bounds and on its step.
    subscript(number field: GeneratorField, millimetersPerUnit unit: Double) -> Double {
        get {
            guard case .number(let minimum, _, _, _, _) = field.kind else { return 0 }
            return (values[field.id]?.number ?? minimum ?? 0) / unit
        }
        set { setNumber(newValue * unit, for: field) }
    }

    /// A number kept within the setting's bounds and on its step (`multipleOf`, counted from 0
    /// as JSON Schema does), so a value converted from inches still validates.
    func setNumber(_ value: Double, for field: GeneratorField) {
        guard case .number(let minimum, let maximum, let step, _, let whole) = field.kind else { return }
        set(.number(Self.kept(value, minimum: minimum, maximum: maximum, step: step ?? (whole ? 1 : nil))), for: field)
    }

    static func kept(_ value: Double, minimum: Double?, maximum: Double?, step: Double?) -> Double {
        var kept = min(max(value, minimum ?? -.infinity), maximum ?? .infinity)
        if let step, step > 0 {
            kept = (kept / step).rounded() * step
            if let maximum, kept > maximum { kept -= step }
            if let minimum, kept < minimum { kept += step }
        }
        return kept
    }

    func set(_ value: GeneratorValue, for field: GeneratorField) {
        guard values[field.id] != value else { return }
        values[field.id] = value
        refresh(after: pause)
    }

    /// The fields the values show now (`x-visible-when`), by group.
    var visibleGroups: [GeneratorForm.Group] {
        form.groups.compactMap { group in
            let fields = group.fields.filter { $0.isVisible(in: values) }
            return fields.isEmpty ? nil : GeneratorForm.Group(id: group.id, title: group.title, isAdvanced: group.isAdvanced, fields: fields)
        }
    }

    // MARK: Findings and Make

    /// The findings about `field`, errors first.
    func findings(for field: GeneratorField) -> [GeneratorFinding] {
        findings.filter { $0.settings.contains(field.id) }.sorted { $0.isError && !$1.isError }
    }

    /// The findings about no field the form shows: the values as a whole, or settings it can't show.
    var generalFindings: [GeneratorFinding] {
        let shown = Set(visibleGroups.flatMap(\.fields).map(\.id))
        return findings.filter { finding in !finding.settings.contains(where: shown.contains) }
    }

    /// Checked, with no errors, and not already making.
    var canMake: Bool {
        phase == .editing && checkedValues == values && !findings.contains(where: \.isError)
    }

    /// Still checking the values as they stand.
    var isChecking: Bool { checkedValues != values }

    /// The size of what the values make, millimeters along X, Y and Z.
    var size: SIMD3<Float>? {
        guard let preview, !isChecking else { return nil }
        let boxes = preview.parts.compactMap(\.stats.bounds)
        guard let first = boxes.first else { return nil }
        let box = boxes.dropFirst().reduce(first) { GeneratorStats.Bounds(min: pointwiseMin($0.min, $1.min), max: pointwiseMax($0.max, $1.max)) }
        return box.size
    }

    /// The made model's name: the manifest's first output title with the values put in
    /// (`{text} Keychain` → "Mia Keychain"), else the generator's title.
    var outputTitle: String {
        let outputs = manifest.value.object?["outputs"]?.array ?? []
        guard var title = outputs.first?.object?["title"]?.string else { return manifest.title }
        for (key, value) in values {
            let text = value.string ?? value.number.map { $0.formatted() } ?? ""
            title = title.replacingOccurrences(of: "{\(key)}", with: text)
        }
        return title.trimmingCharacters(in: .whitespaces)
    }

    /// Make: the build for the values as they stand, handed to `save`, which puts it in a
    /// project and on a plate. A failure stays in the editor, with the values as they were.
    func make(save: @MainActor (GeneratorResult) async throws -> Void) async {
        guard canMake else { return }
        phase = .making
        do {
            let result: GeneratorResult
            if let preview {
                result = preview
            } else {
                result = try await Generators.build(manifest.id, values: values, context: context)
            }
            try await save(result)
        } catch {
            errorMessage = error.localizedDescription
            phase = .editing
        }
    }

    /// Waits for the check and build under way, for tests.
    func settled() async {
        await checking?.value
    }

    /// Checks `values` after `pause`, then builds them when they have no errors.
    private func refresh(after pause: Duration) {
        checking?.cancel()
        let id = manifest.id, values = values, context = context
        checking = Task { [weak self] in
            if pause > .zero {
                try? await Task.sleep(for: pause)
            }
            guard !Task.isCancelled else { return }
            let findings = await Generators.check(id, values: values, context: context)
            guard !Task.isCancelled, let self else { return }
            var preview: GeneratorResult?
            if !findings.contains(where: \.isError) {
                do {
                    preview = try await Generators.build(id, values: values, context: context)
                } catch is CancellationError {
                    return
                } catch GeneratorError.invalid(let found) {
                    self.finish(values, findings: found, preview: nil)
                    return
                } catch {
                    let finding = (error as? GeneratorError).flatMap { error -> GeneratorFinding? in
                        if case .failed(let finding) = error { finding } else { nil }
                    } ?? GeneratorFinding(severity: .error, key: "geometry.failed")
                    self.finish(values, findings: findings + [finding], preview: nil)
                    return
                }
            }
            guard !Task.isCancelled else { return }
            self.finish(values, findings: findings + (preview?.findings ?? []).filter { !findings.contains($0) }, preview: preview)
        }
    }

    private func finish(_ values: GeneratorValues, findings: [GeneratorFinding], preview: GeneratorResult?) {
        guard values == self.values else { return }
        self.findings = findings
        self.preview = preview
        checkedValues = values
    }
}
