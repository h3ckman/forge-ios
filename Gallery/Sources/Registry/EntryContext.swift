// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What an entry's view is drawn from: the variant and state picked under the stage, its
/// controls' values, and the sample language. Entries read their controls through it
/// (`context.flag("badge")`, `context.count("items")`) and pass sample words through
/// `context.text(_:)`, so the Environment sheet's Language switch reaches every entry.
struct EntryContext: Sendable {
    let entry: String
    let variant: String
    let state: EntryState
    let controls: [EntryControl]
    let values: ControlValues
    let sample: SampleLanguage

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
    func text(_ short: String, long: String? = nil) -> String {
        let length = TextLength(rawValue: choice(EntryControl.textLength.id)) ?? .short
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
    /// The Items control as a number, for entries that list things.
    var itemCount: Int { Int(choice(EntryControl.items.id)) ?? 3 }
}
