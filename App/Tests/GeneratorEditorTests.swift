// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import Sampo3DGeometry
import Testing
@testable import Forge

/// The generator editor on Sampo3D's own generators (forge D-61): the form its manifest
/// declares, real builds from the defaults, Make waiting on invalid values, and the run a made
/// model keeps beside it.
@Suite("Create: the generator editor") @MainActor
struct GeneratorEditorTests {
    static func manifest(_ id: String) throws -> GeneratorManifest {
        try #require(Generators.manifest(id), "Sampo3D ships no generator \(id)")
    }

    static func editor(_ id: String, values: GeneratorValues? = nil) async throws -> GeneratorEditorModel {
        let model = GeneratorEditorModel(manifest: try manifest(id), values: values)
        model.pause = .zero
        await model.settled()
        return model
    }

    // MARK: The form

    @Test("Name Keychain's form: its three groups, in order, with only the settings it declares")
    func keychainForm() throws {
        let form = GeneratorForm(manifest: try Self.manifest("text-keychain"))
        #expect(form.groups.map(\.title) == ["Text", "Plate", "Ring Hole"])
        #expect(form.groups.map { $0.fields.map(\.id) } == [
            ["text", "font", "letter_height"], ["border", "plate_thickness", "raised"], ["ring_side", "hole"],
        ])
        let settings = try #require(Self.manifestSettings("text-keychain"))
        #expect(Set(form.fields.map(\.id)) == settings)
        #expect(form.fields.first { $0.id == "font" }?.kind == .font)
        #expect(form.fields.first { $0.id == "letter_height" }?.kind
            == .number(minimum: 6, maximum: 40, step: 0.5, unit: .millimeters, whole: false))
        #expect(form.fields.first { $0.id == "text" }?.kind == .text(minLength: 1, maxLength: 24))
    }

    @Test("Name Plate's form: Text and Plate, its shapes with their titles")
    func plateForm() throws {
        let form = GeneratorForm(manifest: try Self.manifest("name-plate"))
        #expect(form.groups.map(\.title) == ["Text", "Plate"])
        guard case .choice(let shapes)? = form.fields.first(where: { $0.id == "shape" })?.kind else {
            Issue.record("shape isn't a choice")
            return
        }
        #expect(shapes.map(\.title) == ["Rectangle", "Rounded Rectangle", "Pill", "Oval", "Follow the Letters"])
        #expect(Set(form.fields.map(\.id)) == (try #require(Self.manifestSettings("name-plate"))))
    }

    @Test("The ring hole's size hides when there's no ring hole")
    func visibleWhen() async throws {
        let model = try await Self.editor("text-keychain")
        let ring = try #require(model.form.groups.first { $0.id == "ring" })
        let side = try #require(ring.fields.first { $0.id == "ring_side" })
        #expect(model.visibleGroups.first { $0.id == "ring" }?.fields.map(\.id) == ["ring_side", "hole"])
        model[string: side] = "none"
        #expect(model.visibleGroups.first { $0.id == "ring" }?.fields.map(\.id) == ["ring_side"])
    }

    @Test("A number stays within its bounds and on its step, whatever unit it was typed in",
          arguments: [(13.97, 14.0), (5.0, 6.0), (41.0, 40.0), (39.9, 40.0), (20.2, 20.0)])
    func numbersKept(_ typed: Double, _ kept: Double) {
        #expect(GeneratorEditorModel.kept(typed, minimum: 6, maximum: 40, step: 0.5) == kept)
    }

    @Test("Lengths show in inches and are kept in millimeters")
    func inches() async throws {
        let model = try await Self.editor("text-keychain")
        let height = try #require(model.form.fields.first { $0.id == "letter_height" })
        #expect(abs(model[number: height, millimetersPerUnit: 25.4] - 14 / 25.4) < 0.0001)
        model[number: height, millimetersPerUnit: 25.4] = 0.55
        #expect(model.values["letter_height"] == .number(14))
    }

    // MARK: Builds

    @Test("Each generator makes a closed part from its defaults, within its manifest's bounds",
          arguments: [("text-keychain", 2.4 + 1.2, 14.0), ("name-plate", 3.0 + 1.0, 20.0)])
    func defaultsBuild(_ id: String, height: Double, letterHeight: Double) async throws {
        let model = try await Self.editor(id)
        #expect(model.findings.filter(\.isError).isEmpty)
        let result = try #require(model.preview)
        #expect(!result.parts.isEmpty)
        for part in result.parts {
            #expect(part.stats.triangleCount > 0)
            #expect(part.stats.isWatertight, "\(id)'s \(part.id) isn't closed")
            #expect(part.stats.volume > 0)
        }
        let size = try #require(model.size)
        #expect(abs(Double(size.z) - height) < 0.01, "\(id) is \(size.z) mm high")
        #expect(Double(size.y) >= letterHeight, "\(id) is \(size.y) mm deep for \(letterHeight) mm letters")
        #expect(Double(size.x) > Double(size.y), "\(id)'s name runs along X")
        #expect(model.canMake)
        #expect(model.outputTitle == (id == "text-keychain" ? "Thingforge Keychain" : "Thingforge Name Plate"))
    }

    @Test("Values the core refuses keep Make off, with the finding under its setting")
    func invalidDisablesMake() async throws {
        let model = try await Self.editor("text-keychain")
        let text = try #require(model.form.fields.first { $0.id == "text" })
        model[string: text] = ""
        #expect(!model.canMake, "Make waits while the values are checked")
        await model.settled()
        #expect(!model.canMake)
        #expect(model.preview == nil)
        #expect(model.findings(for: text).contains { $0.isError })

        model[string: text] = String(repeating: "W", count: 25)
        await model.settled()
        #expect(!model.canMake)
        #expect(model.findings(for: text).map(\.key).contains("values.too_long"))

        model[string: text] = "Mia"
        await model.settled()
        #expect(model.canMake)
        #expect(model.outputTitle == "Mia Keychain")
    }

    @Test("Cut-in letters deeper than the plate keep Make off and point at the depth")
    func crossSettingFinding() async throws {
        let model = try await Self.editor("name-plate", values: ["text": "Mia", "font": "fredoka-bold", "letter_height": 20,
                                                                 "text_style": "cut_in", "depth": 3, "thickness": 3])
        #expect(!model.canMake)
        let depth = try #require(model.form.fields.first { $0.id == "depth" })
        #expect(model.findings(for: depth).map(\.key) == ["name-plate.cut_too_deep"])
    }

    @Test("A finding reads in the person's units")
    func messages() throws {
        let form = GeneratorForm(manifest: try Self.manifest("text-keychain"))
        let height = try #require(form.fields.first { $0.id == "letter_height" })
        let finding = GeneratorFinding(severity: .error, key: "values.below_minimum", arguments: ["minimum": 6], settings: ["letter_height"])
        let locale = Locale(identifier: "en_US")
        #expect(GeneratorFindingMessage.text(for: finding, field: height, units: DisplayUnits(length: .millimeters, locale: locale))
            == "Use at least 6 mm.")
        #expect(GeneratorFindingMessage.text(for: finding, field: height, units: DisplayUnits(length: .inches, locale: locale))
            == "Use at least 0.24 in.")
    }

    // MARK: Make

    @Test("Make saves the run beside the model: the generator, every value, the font and the output")
    func run() async throws {
        let model = try await Self.editor("text-keychain")
        let result = try #require(model.preview)
        let stl = try result.mesh.stlData(header: "Thingforge generator: text-keychain")
        let run = GeneratorMaker.run(of: result, manifest: model.manifest, file: "Thingforge Keychain.stl", stl: stl,
                                     fonts: Generators.fonts, created: Date(timeIntervalSince1970: 0))
        #expect(run.format == 1)
        #expect(run.generator.id == "text-keychain")
        #expect(run.generator.version == model.manifest.version)
        #expect(run.generator.manifest.count == 64)
        #expect(run.values["text"] == "Thingforge")
        #expect(run.fonts.map(\.id) == ["fredoka-bold"])
        #expect(run.fonts.first?.source == "bundled")
        #expect(run.outputs.map(\.id) == ["keychain"])
        #expect(run.outputs.first?.sha256 == GeneratorMaker.sha256(stl))
        #expect(run.app.platform == "ios")
        let json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder.forge.encode(run)) as? [String: Any])
        #expect(Set(json.keys).isSuperset(of: ["format", "generator", "core", "values", "outputs", "app", "created"]))
        #expect((stl.count - 84) / 50 == result.parts.reduce(0) { $0 + $1.stats.triangleCount })
    }

    @Test("Opening a generator by an id the app doesn't have says so, and opens nothing")
    func unknownGenerator() {
        let flow = CreateFlow()
        flow.openGenerator("no-such-generator", session: nil)
        #expect(flow.generator == nil)
        #expect(flow.errorMessage != nil)
        flow.openGenerator("name-plate", session: flow.session)
        #expect(flow.generator?.manifest.id == "name-plate")
    }

    /// The setting ids the manifest declares.
    static func manifestSettings(_ id: String) -> Set<String>? {
        guard let manifest = Generators.manifest(id),
              let properties = manifest.value.object?["settings"]?.object?["properties"]?.object else { return nil }
        return Set(properties.keys)
    }
}
