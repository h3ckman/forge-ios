// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DGeometry

/// One setting a generator's manifest declares (forge `spec/generator.schema.json`, format 2),
/// as its form shows it. Values stay in the manifest's own units: lengths in millimeters, which
/// the form shows in the person's unit.
struct GeneratorField: Identifiable, Hashable, Sendable {
    /// What control a setting takes, from its JSON Schema type and its `x-` hints.
    enum Kind: Hashable, Sendable {
        /// A string, with the lengths the manifest allows.
        case text(minLength: Int?, maxLength: Int?)
        /// A number (`whole` for an `integer`), with its bounds and step, in `unit`.
        case number(minimum: Double?, maximum: Double?, step: Double?, unit: Unit, whole: Bool)
        /// One of the manifest's `enum` values, with the words people see.
        case choice([Option])
        /// The id of a font in `Generators.fonts` (`x-kind: font`).
        case font
        /// A Boolean.
        case toggle
    }

    /// A number's unit (`x-unit`).
    enum Unit: String, Hashable, Sendable {
        /// Millimeters, shown in the person's length unit.
        case millimeters = "mm"
        case degrees = "deg"
        case percent
        /// A count or ratio, with no unit.
        case none
    }

    /// An `enum` value and its title (`x-enum-titles`).
    struct Option: Hashable, Sendable, Identifiable {
        let value: String
        let title: String
        var id: String { value }
    }

    let id: String
    /// The manifest's title, in title case.
    let title: String
    /// The manifest's one-sentence description.
    let summary: String?
    let kind: Kind
    /// The manifest's default; `nil` when the setting must be given.
    let defaultValue: GeneratorValue?
    /// The form group's id (`x-group`).
    let group: String?
    /// The JSON Schema the values must match for the setting to show (`x-visible-when`).
    let visibleWhen: GeneratorValue?

    /// Reads one setting; `nil` for a kind this form can't show yet (an image, a color, a
    /// printer axis), whose default the core applies.
    init?(id: String, schema: [String: GeneratorValue]) {
        guard let title = schema["title"]?.string, let kind = Self.kind(of: schema) else { return nil }
        self.id = id
        self.title = title
        summary = schema["description"]?.string
        self.kind = kind
        defaultValue = schema["default"]
        group = schema["x-group"]?.string
        visibleWhen = schema["x-visible-when"]
    }

    private static func kind(of schema: [String: GeneratorValue]) -> Kind? {
        if let values = schema["enum"]?.array?.compactMap(\.string) {
            let titles = schema["x-enum-titles"]?.array?.compactMap(\.string) ?? []
            return .choice(values.enumerated().map { index, value in
                Option(value: value, title: index < titles.count ? titles[index] : value)
            })
        }
        switch (schema["type"]?.string, schema["x-kind"]?.string) {
        case ("string", "font"?): return .font
        case ("string", nil): return .text(minLength: schema["minLength"]?.number.map { Int($0) },
                                           maxLength: schema["maxLength"]?.number.map { Int($0) })
        case ("number", nil), ("integer", nil):
            guard let unit = Unit(rawValue: schema["x-unit"]?.string ?? Unit.none.rawValue) else { return nil }
            return .number(minimum: schema["minimum"]?.number ?? schema["exclusiveMinimum"]?.number,
                           maximum: schema["maximum"]?.number ?? schema["exclusiveMaximum"]?.number,
                           step: schema["multipleOf"]?.number, unit: unit, whole: schema["type"]?.string == "integer")
        case ("boolean", nil): return .toggle
        default: return nil
        }
    }

    /// The settings this one's visibility depends on.
    var dependsOn: [String] {
        visibleWhen?.object?["properties"]?.object.map { Array($0.keys).sorted() } ?? []
    }

    /// Whether the values match `x-visible-when`. Reads the parts of JSON Schema manifests use
    /// for it: `properties` with `const`, `enum` and `not`; a condition it can't read shows the
    /// setting, so nothing is hidden by mistake.
    func isVisible(in values: GeneratorValues) -> Bool {
        guard let condition = visibleWhen?.object else { return true }
        guard let properties = condition["properties"]?.object else { return true }
        return properties.allSatisfy { setting, schema in
            Self.matches(values[setting], schema)
        }
    }

    private static func matches(_ value: GeneratorValue?, _ schema: GeneratorValue) -> Bool {
        guard let schema = schema.object else { return true }
        if let constant = schema["const"], value != constant { return false }
        if let options = schema["enum"]?.array, !options.contains(where: { $0 == value }) { return false }
        if let not = schema["not"], matches(value, not) { return false }
        return true
    }
}
