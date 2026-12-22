// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ModelViewer
import OSLog
import Sampo3DGeometry

/// An Original Thingforge builds on the device rather than downloads: a preset of one of the
/// generators in Sampo3D's core (forge D-61), from the catalog's `generator` values. People may
/// change its sizes on its page; the core checks and builds them.
struct BuiltOriginal: Hashable, Sendable {
    let manifest: GeneratorManifest
    /// The catalog's values: the preset, with its kind (a Basic Shape's `shape`) and its sizes.
    let preset: GeneratorValues

    /// The Original's preset, when it's built on the device and the core ships its generator.
    init?(_ item: CatalogItem) {
        guard item.access == .build, let generator = item.generator, let manifest = Generators.manifest(generator.id) else { return nil }
        self.manifest = manifest
        preset = generator.values.mapValues(GeneratorValue.init)
    }

    /// The sizes people may change: the manifest's number settings that show for the preset,
    /// those shown only for its kind first (a tube's diameters), then the rest (its height), as
    /// the Originals listed their sizes before they were presets.
    var fields: [GeneratorField] {
        let values = self.values()
        let shown = GeneratorForm(manifest: manifest).fields.filter { field in
            guard case .number = field.kind else { return false }
            return field.isVisible(in: values)
        }
        return shown.filter { !$0.dependsOn.isEmpty } + shown.filter(\.dependsOn.isEmpty)
    }

    /// The preset's size for each field, in millimeters by setting id: what Reset Sizes goes back to.
    var presetSizes: [String: Double] {
        fields.reduce(into: [:]) { sizes, field in
            if let size = (preset[field.id] ?? field.defaultValue)?.number { sizes[field.id] = size }
        }
    }

    /// The generator's values: the preset, with `sizes` (millimeters by setting id) over it.
    func values(_ sizes: [String: Double] = [:]) -> GeneratorValues {
        sizes.reduce(into: preset) { values, size in values[size.key] = .number(size.value) }
    }

    /// The core's errors and warnings for `sizes`.
    func findings(_ sizes: [String: Double]) -> [GeneratorFinding] {
        Generators.check(manifest.id, values: values(sizes))
    }

    func build(_ sizes: [String: Double]) async throws -> GeneratorResult {
        try await Generators.build(manifest.id, values: values(sizes))
    }

    /// The Original at `sizes`, as plate objects.
    func objects(_ sizes: [String: Double], name: String) async throws -> [ImportedObject] {
        try await build(sizes).plateObjects(named: name, manifest: manifest)
    }

    /// The Originals in `items` that are built on the device, with their size at the preset in
    /// `dimensions`, as Discover's cards judge fit by it; other items as they are.
    static func sized(_ items: [CatalogItem]) async -> [CatalogItem] {
        var sized: [CatalogItem] = []
        for var item in items {
            if item.dimensions == nil, let original = BuiltOriginal(item) {
                do {
                    if let size = try await original.build([:]).size {
                        item.dimensions = Dimensions(x: Double(size.x), y: Double(size.y), z: Double(size.z))
                    }
                } catch {
                    // The card shows no fit; its page builds again and says what's wrong.
                    log.error("Original \(item.id.key, privacy: .public) didn't build at its preset: \(error.localizedDescription, privacy: .public)")
                }
            }
            sized.append(item)
        }
        return sized
    }

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "catalog")
}

private extension GeneratorValue {
    init(_ value: CatalogSettingValue) {
        switch value {
        case .number(let number): self = .number(number)
        case .text(let text): self = .string(text)
        case .flag(let flag): self = .bool(flag)
        }
    }
}
