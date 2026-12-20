// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import Sampo3DGeometry
import SwiftUI

// A generator's editor (UI-7) on Sampo3D's own manifests (SWIFTUI-3): each generator at its
// defaults, values the core refuses, inches, an accessibility size, and dark.

extension GeneratorEditorModel {
    /// The editor of one of the core's generators, at its defaults or with `values`.
    static func sample(_ id: String = "text-keychain", values: GeneratorValues? = nil) -> GeneratorEditorModel {
        guard let manifest = Generators.manifest(id) else { preconditionFailure("Sampo3D ships no generator \(id)") }
        let model = GeneratorEditorModel(manifest: manifest, values: values)
        model.pause = .zero
        return model
    }

    /// Name Plate with no text and letters cut deeper than the plate: Make waits.
    static var sampleInvalid: GeneratorEditorModel {
        sample("name-plate", values: ["text": "", "font": "fredoka-bold", "letter_height": 20, "text_style": "cut_in",
                                      "depth": 3, "thickness": 3, "margin": 5, "shape": "rounded"])
    }
}

private struct GeneratorEditorPreview: View {
    var model = GeneratorEditorModel.sample()
    var units = DisplayUnits(length: .millimeters)

    var body: some View {
        GeneratorEditorView(model: model) { _ in }
            .environment(\.displayUnits, units)
    }
}

#Preview("Name Keychain") { GeneratorEditorPreview() }
#Preview("Name Plate") { GeneratorEditorPreview(model: .sample("name-plate")) }
#Preview("Can't make") { GeneratorEditorPreview(model: .sampleInvalid) }
#Preview("Inches") { GeneratorEditorPreview(units: DisplayUnits(length: .inches)) }
#Preview("AX3") { GeneratorEditorPreview().dynamicTypeSize(.accessibility3) }
#Preview("Dark") { GeneratorEditorPreview(model: .sample("name-plate")).preferredColorScheme(.dark) }
#endif
