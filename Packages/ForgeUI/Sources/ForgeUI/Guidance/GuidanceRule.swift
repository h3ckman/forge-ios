// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// A value the app records about itself: whether a printer is set up, how many projects
/// there are, which slicer is chosen.
public enum GuidanceValue: Codable, Hashable, Sendable {
    case bool(Bool)
    case number(Double)
    case string(String)

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let value = try? c.decode(Bool.self) { self = .bool(value) }
        else if let value = try? c.decode(Double.self) { self = .number(value) }
        else { self = .string(try c.decode(String.self)) }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .bool(let value): try c.encode(value)
        case .number(let value): try c.encode(value)
        case .string(let value): try c.encode(value)
        }
    }
}

/// When a tip may show, from what the user did (events) and what the app knows (facts):
///
///     {"event": "slice.finished", "atLeast": 2, "withinDays": 30}
///     {"fact": "printer.configured", "is": false}
///     {"fact": "projects.count", "atLeast": 3}
///     {"all": [...]}, {"any": [...]}, {"not": {...}}
public indirect enum GuidanceRule: Decodable, Hashable, Sendable {
    case all([GuidanceRule])
    case any([GuidanceRule])
    case not(GuidanceRule)
    /// The event happened at least this many times (within the last days, if given).
    case event(String, atLeast: Int, withinDays: Double?)
    /// The fact has this value.
    case fact(String, is: GuidanceValue)
    /// The fact is a number at least this large.
    case factAtLeast(String, Double)

    private enum CodingKeys: String, CodingKey { case all, any, not, event, atLeast, withinDays, fact, `is` }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let rules = try c.decodeIfPresent([GuidanceRule].self, forKey: .all) { self = .all(rules) }
        else if let rules = try c.decodeIfPresent([GuidanceRule].self, forKey: .any) { self = .any(rules) }
        else if let rule = try c.decodeIfPresent(GuidanceRule.self, forKey: .not) { self = .not(rule) }
        else if let name = try c.decodeIfPresent(String.self, forKey: .event) {
            self = .event(name, atLeast: Int(try c.decodeIfPresent(Double.self, forKey: .atLeast) ?? 1),
                          withinDays: try c.decodeIfPresent(Double.self, forKey: .withinDays))
        } else if let name = try c.decodeIfPresent(String.self, forKey: .fact) {
            if let value = try c.decodeIfPresent(GuidanceValue.self, forKey: .is) { self = .fact(name, is: value) }
            else if let least = try c.decodeIfPresent(Double.self, forKey: .atLeast) { self = .factAtLeast(name, least) }
            else {
                throw DecodingError.dataCorruptedError(forKey: .fact, in: c, debugDescription: "a fact rule needs is or atLeast")
            }
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "a rule is all, any, not, event, or fact"))
        }
    }
}

/// What guidance rules read: events with their dates and facts. Kept on the device only
/// (D-24): nothing is sent anywhere.
public struct GuidanceSignals: Codable, Hashable, Sendable {
    public var events: [String: [Date]] = [:]
    public var facts: [String: GuidanceValue] = [:]

    /// How many dates each event keeps.
    public static let eventHistory = 50

    public init() {}

    public mutating func donate(_ event: String, at date: Date = .now) {
        events[event, default: []].append(date)
        if events[event]!.count > Self.eventHistory { events[event]!.removeFirst(events[event]!.count - Self.eventHistory) }
    }

    /// Whether a rule holds now; no rule always holds.
    public func satisfies(_ rule: GuidanceRule?, now: Date = .now) -> Bool {
        guard let rule else { return true }
        switch rule {
        case .all(let rules): return rules.allSatisfy { satisfies($0, now: now) }
        case .any(let rules): return rules.contains { satisfies($0, now: now) }
        case .not(let rule): return !satisfies(rule, now: now)
        case .event(let name, let atLeast, let days):
            let dates = events[name] ?? []
            let counted = days.map { days in dates.filter { now.timeIntervalSince($0) <= days * 86_400 } } ?? dates
            return counted.count >= atLeast
        case .fact(let name, let value):
            return facts[name] == value || (facts[name] == nil && value == .bool(false))
        case .factAtLeast(let name, let least):
            if case .number(let number) = facts[name] { return number >= least }
            return false
        }
    }
}
