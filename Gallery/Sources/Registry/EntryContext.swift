// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What an entry's view is drawn from: the variant and state picked under the stage, its
/// controls' values, the sample language and the sample data's conditions. Entries read their
/// controls through it (`context.flag("badge")`, `context.count("items")`), pass sample words
/// through `context.text(_:)` and take sample data from it (`context.printers`,
/// `context.temperature(215)`), so the Environment sheet's switches reach every entry.
struct EntryContext: Sendable {
    let entry: String
    let variant: String
    let state: EntryState
    let controls: [EntryControl]
    let values: ControlValues
    let sample: SampleLanguage
    /// Density, units, region and Offline from the Environment sheet (`\.sampleConditions`).
    var conditions = SampleConditions()

    /// The identifier for a part of the entry, for UI tests: `native.toggle.wifi`.
    func id(_ part: String) -> String { "\(entry).\(part)" }

    /// A toggle control's value.
    func flag(_ control: String) -> Bool {
        if case .flag(let on)? = values[control] { return on }
        if case .toggle(let on)? = kind(control) { return on }
        return false
    }

    /// A choice control's value: one of its options.
    func choice(_ control: String) -> String {
        if case .choice(let option)? = values[control] { return option }
        if case .choice(_, let initial)? = kind(control) { return initial }
        return ""
    }

    /// A count control's value.
    func count(_ control: String) -> Int {
        if case .count(let n)? = values[control] { return n }
        if case .count(_, let initial)? = kind(control) { return initial }
        return 0
    }

    /// Sample words, in the sample language and at the length the Text control asks for:
    /// `context.text("Ender 3 Pro")`, or `context.text("Ender 3 Pro", long: "Ender 3 Pro in the workshop")`.
    /// Busy sample data reads Short as Long, until the Text control is changed.
    func text(_ short: String, long: String? = nil) -> String {
        var length = TextLength(rawValue: choice(EntryControl.textLength.id)) ?? .short
        if values[EntryControl.textLength.id] == nil, conditions.density == .busy { length = .long }
        let words: String
        switch length {
        case .short: words = short
        case .long: words = long ?? short
        case .stress: words = Array(repeating: long ?? short, count: 3).joined(separator: " ")
        }
        return sample.transform(words)
    }

    private func kind(_ control: String) -> EntryControl.Kind? { controls.first { $0.id == control }?.kind }
}

/// An entry's own control (Storybook's "knobs"), shown in the Controls panel.
struct EntryControl: Identifiable, Sendable {
    enum Kind: Sendable, Equatable {
        case toggle(Bool)
        case choice(options: [String], initial: String)
        case count(ClosedRange<Int>, initial: Int)
    }

    let id: String
    let name: LocalizedStringResource
    let kind: Kind

    static func toggle(_ id: String, _ name: LocalizedStringResource, _ initial: Bool = false) -> EntryControl {
        EntryControl(id: id, name: name, kind: .toggle(initial))
    }

    static func choice(_ id: String, _ name: LocalizedStringResource, _ options: [String], initial: String? = nil) -> EntryControl {
        EntryControl(id: id, name: name, kind: .choice(options: options, initial: initial ?? options.first ?? ""))
    }

    static func count(_ id: String, _ name: LocalizedStringResource, _ range: ClosedRange<Int>, initial: Int) -> EntryControl {
        EntryControl(id: id, name: name, kind: .count(range, initial: initial))
    }

    /// Short, Long or Stress, read by `EntryContext.text(_:long:)`.
    static let textLength = choice("text", "Text length", TextLength.allCases.map(\.rawValue))
    /// The item counts the stress checks use: 0, 1, 3, 50, 500.
    static let items = choice("items", "Items", ["0", "1", "3", "50", "500"], initial: "3")
    static let showImage = toggle("image", "Show image", true)
    static let showBadge = toggle("badge", "Show badge")
}

enum TextLength: String, CaseIterable, Sendable {
    case short = "Short", long = "Long", stress = "Stress"
}

/// The values set in the Controls panel; a missing one is the control's default.
struct ControlValues: Sendable, Equatable {
    enum Value: Sendable, Equatable {
        case flag(Bool)
        case choice(String)
        case count(Int)
    }

    private var storage: [String: Value] = [:]

    subscript(_ control: String) -> Value? {
        get { storage[control] }
        set { storage[control] = newValue }
    }

    var isEmpty: Bool { storage.isEmpty }
}

extension EntryContext {
    /// The Items control as a number, for entries that list things. Until the control is
    /// changed it follows the Sample data switch: none for Empty, 50 for Busy, the control's
    /// default for Typical.
    var itemCount: Int {
        if values[EntryControl.items.id] == nil, conditions.density != .typical { return conditions.density.itemCount }
        return Int(choice(EntryControl.items.id)) ?? 3
    }

    /// Empty, Typical or Busy, from the Environment sheet.
    var sampleDensity: SampleDensity { conditions.density }

    /// True when the Environment sheet's Offline switch is on: an entry shows its offline state.
    var isOffline: Bool { conditions.offline }

    /// The sample printers, sized for the density and offline when Offline is on.
    var printers: [Samples.Printer] { Samples.printers(conditions) }
    /// The sample models, sized for the density.
    var models: [Samples.Model] { Samples.models(conditions) }
    /// The sample filaments, sized for the density.
    var filaments: [Samples.Filament] { Samples.filaments(conditions) }
    /// The sample print history, sized for the density.
    var prints: [Samples.Print] { Samples.prints(conditions) }

    /// A temperature given in °C, in the chosen unit and region: "215 °C", "419 °F".
    func temperature(_ celsius: Double) -> String { conditions.temperature(celsius) }
    /// A length given in millimeters, in the chosen unit and region: "0.2 mm", "0.008 in".
    func length(_ millimeters: Double, fractionDigits: Int = 1) -> String {
        conditions.length(millimeters, fractionDigits: fractionDigits)
    }
    /// A number in the chosen region's format.
    func number(_ value: Double, fractionDigits: Int = 0) -> String { conditions.number(value, fractionDigits: fractionDigits) }
    /// A sample date ("2026-12-12") in the chosen region's format.
    func date(_ iso: String) -> String { conditions.date(iso) }
}
