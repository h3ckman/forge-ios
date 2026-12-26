// SPDX-License-Identifier: MPL-2.0
import PrinterKit

/// What a recording may keep of a host's reply. Only what a rule names survives, with the
/// type the rule names: a field a new version adds is dropped until someone allows it.
/// `null` stays `null` everywhere, since hosts use it for "none".
indirect enum FieldRule: Sendable {
    case number
    case flag
    /// One of the host's own words; any other is dropped.
    case word(Set<String>)
    /// Text, replaced by what the closure returns; dropped when that's `nil`.
    case text(@Sendable (String, inout NeutralNames) -> String?)
    /// A number that identifies something, always written as this one.
    case always(Double)
    case object([String: FieldRule])
    /// An object whose keys the host chooses: each key's neutral name and rule, or `nil`
    /// to drop it.
    case members(@Sendable (String, inout NeutralNames) -> (key: String, rule: FieldRule)?)
    /// `last`: keep only this many elements, from the end.
    case list(FieldRule, last: Int? = nil)
    /// A list of names whose order says nothing. Sorted first, so that the neutral names
    /// sort as the originals did.
    case names(FieldRule)
    /// An array with a rule per place.
    case tuple([FieldRule])
    /// An object whose rule depends on the word under a key; dropped for other words.
    case variant(key: String, [String: FieldRule])
    /// For rules that contain themselves (folders in folders).
    case nested(@Sendable () -> FieldRule)

    func apply(to value: JSONValue, _ names: inout NeutralNames) -> JSONValue? {
        if value.isNull { return .null }
        switch self {
        case .number: return value.doubleValue.map(JSONValue.number)
        case .flag: return value.boolValue.map(JSONValue.bool)
        case .word(let known): return value.stringValue.flatMap { known.contains($0) ? .string($0) : nil }
        case .text(let replace): return value.stringValue.flatMap { replace($0, &names) }.map(JSONValue.string)
        case .always(let number): return .number(number)
        case .object(let rules):
            return Self.members(of: value, &names) { key, _ in rules[key].map { (key, $0) } }
        case .members(let rule):
            return Self.members(of: value, &names, rule: rule)
        case .list(let rule, let last):
            guard let array = value.arrayValue else { return nil }
            return .array(array.suffix(last ?? array.count).compactMap { rule.apply(to: $0, &names) })
        case .names(let rule):
            guard let array = value.arrayValue?.compactMap(\.stringValue) else { return nil }
            return .array(array.sorted().compactMap { rule.apply(to: .string($0), &names) })
        case .tuple(let rules):
            guard let array = value.arrayValue else { return nil }
            return .array(zip(rules, array).map { rule, element in rule.apply(to: element, &names) ?? .null })
        case .variant(let key, let rules):
            guard let word = value[key]?.stringValue, let rule = rules[word],
                  var object = rule.apply(to: value, &names)?.objectValue else { return nil }
            object[key] = .string(word)
            return .object(object)
        case .nested(let rule):
            return rule().apply(to: value, &names)
        }
    }

    /// In key order, so that the same host gives the same neutral names every time.
    private static func members(
        of value: JSONValue, _ names: inout NeutralNames,
        rule: (String, inout NeutralNames) -> (key: String, rule: FieldRule)?
    ) -> JSONValue? {
        guard let object = value.objectValue else { return nil }
        var kept: [String: JSONValue] = [:]
        for (key, member) in object.sorted(by: { $0.key < $1.key }) {
            guard let (name, rule) = rule(key, &names), let value = rule.apply(to: member, &names) else { continue }
            kept[name] = value
        }
        return .object(kept)
    }
}

extension FieldRule {
    static func name(_ kind: NeutralNames.Kind) -> FieldRule { .text { raw, names in names.name(kind, for: raw) } }
    static let file = FieldRule.text { raw, names in names.filePath(raw) }
    static let folder = FieldRule.text { raw, names in names.folderPath(raw) }
    static let webcamAddress = FieldRule.text { raw, names in names.webcamAddress(raw) }
    static let version = FieldRule.text { raw, _ in NeutralNames.version(raw) }
    static let softwareName = FieldRule.text { raw, _ in NeutralNames.softwareName(raw) }
    static let message = FieldRule.text { raw, _ in NeutralNames.message(raw) }
    static let consoleLine = FieldRule.text { raw, _ in NeutralNames.consoleLine(raw) }
    static let aspectRatio = FieldRule.word(["16:9", "4:3"])
    static let numbers = FieldRule.list(.number)
}
