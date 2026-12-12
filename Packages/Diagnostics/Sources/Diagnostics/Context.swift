// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A word the app may put in a report's context: a screen, a connector kind, a feature switch.
/// Made from a string literal in the app's code (`ContextTag("prepare")`), never from text a
/// person typed or a name of theirs, and checked against a small alphabet when read back, so a
/// file, project or printer name can't end up in a report through it.
public struct ContextTag: Sendable, Hashable, Codable, CustomStringConvertible {
    public let rawValue: String

    public init(_ literal: StaticString) {
        let text = literal.description
        precondition(Self.isValid(text), "A ContextTag is lowercase letters, digits, '.', '_' or '-', at most 40")
        rawValue = text
    }

    /// For tags read back from storage. Anything outside the alphabet is dropped.
    init?(checking text: String) {
        guard Self.isValid(text) else { return nil }
        rawValue = text
    }

    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let tag = ContextTag(checking: text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a context tag"))
        }
        self = tag
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }

    public var description: String { rawValue }

    static func isValid(_ text: String) -> Bool {
        guard (1...40).contains(text.count), let first = text.unicodeScalars.first,
              ("a"..."z").contains(first) || ("0"..."9").contains(first) else { return false }
        return text.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || "._-".unicodeScalars.contains($0) }
    }
}

/// One of the app's own binaries (the app, its frameworks and extensions) with its UUID: what
/// `tools/diagnostics/symbolicate.py` needs to pick the matching dSYMs.
public struct BinaryImage: Sendable, Hashable, Codable {
    public var name: String
    public var uuid: UUID

    public init?(name: String, uuid: UUID) {
        guard ContextValues.isBinaryName(name) else { return nil }
        self.name = name
        self.uuid = uuid
    }
}

/// What the app was doing, kept beside each report so it says more than a stack can: versions,
/// the device, the screen, the printer connector's kind, feature switches and demo mode.
///
/// It never holds file or project names, printer names or addresses, keys or typed text. The
/// types enforce it: free text can only enter through the checked setters below, which take
/// versions, model identifiers and OS versions in their usual shapes and drop anything else;
/// the rest are `ContextTag`s. The privacy test in `ContextTests` feeds every setter names,
/// paths, addresses and keys and checks none reaches the encoded context.
public struct DiagnosticsContext: Sendable, Hashable, Codable {
    public private(set) var appVersion: String?
    public private(set) var appBuild: String?
    public private(set) var appBinaryUUID: UUID?
    public private(set) var ownBinaries: [BinaryImage]
    /// Engine and library versions by tag, such as `slicerkit` → `0.1.2`.
    public private(set) var components: [String: String]
    public private(set) var deviceModel: String?
    public private(set) var osVersion: String?
    public var screen: ContextTag?
    public var connector: ContextTag?
    /// Feature switches by tag (on or off).
    public private(set) var switches: [String: Bool]
    public var demoMode: Bool
    /// When this context was recorded.
    public var capturedAt: Date

    public init(capturedAt: Date = .now) {
        ownBinaries = []
        components = [:]
        switches = [:]
        demoMode = false
        self.capturedAt = capturedAt
    }

    public mutating func setApp(version: String?, build: String?) {
        appVersion = version.flatMap(ContextValues.version)
        appBuild = build.flatMap(ContextValues.version)
    }

    public mutating func setBinaries(app uuid: UUID?, own: [BinaryImage]) {
        appBinaryUUID = uuid
        ownBinaries = Array(own.prefix(32))
    }

    public mutating func setComponent(_ tag: ContextTag, version: String?) {
        components[tag.rawValue] = version.flatMap(ContextValues.version)
    }

    public mutating func setDevice(model: String?, os: String?) {
        deviceModel = model.flatMap(ContextValues.deviceModel)
        osVersion = os.flatMap(ContextValues.osVersion)
    }

    public mutating func setSwitch(_ tag: ContextTag, _ isOn: Bool) {
        switches[tag.rawValue] = isOn
    }

    public init(from decoder: any Decoder) throws {
        // Read back through the same checks, so a context file edited by hand or written by an
        // older build can't bring in anything the setters would refuse.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(capturedAt: (try? c.decode(Date.self, forKey: .capturedAt)) ?? .distantPast)
        setApp(version: try? c.decode(String.self, forKey: .appVersion), build: try? c.decode(String.self, forKey: .appBuild))
        setBinaries(app: try? c.decode(UUID.self, forKey: .appBinaryUUID),
                    own: (try? c.decode([BinaryImage].self, forKey: .ownBinaries)) ?? [])
        for (key, value) in (try? c.decode([String: String].self, forKey: .components)) ?? [:] {
            if let tag = ContextTag(checking: key) { components[tag.rawValue] = ContextValues.version(value) }
        }
        setDevice(model: try? c.decode(String.self, forKey: .deviceModel), os: try? c.decode(String.self, forKey: .osVersion))
        screen = try? c.decode(ContextTag.self, forKey: .screen)
        connector = try? c.decode(ContextTag.self, forKey: .connector)
        for (key, value) in (try? c.decode([String: Bool].self, forKey: .switches)) ?? [:] {
            if let tag = ContextTag(checking: key) { switches[tag.rawValue] = value }
        }
        demoMode = (try? c.decode(Bool.self, forKey: .demoMode)) ?? false
    }

    /// Whether `uuid` is one of the app's own binaries.
    public func isOwnBinary(_ uuid: UUID?) -> Bool {
        guard let uuid else { return false }
        return uuid == appBinaryUUID || ownBinaries.contains { $0.uuid == uuid }
    }
}

extension BinaryImage {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let name = try c.decode(String.self, forKey: .name)
        guard let image = BinaryImage(name: name, uuid: try c.decode(UUID.self, forKey: .uuid)) else {
            throw DecodingError.dataCorruptedError(forKey: .name, in: c, debugDescription: "Not a binary name")
        }
        self = image
    }
}

/// The shapes free-text context values must have.
enum ContextValues {
    /// "0.1.0", "42", "2.5.3-beta.1+7": one to three numbers joined by dots, then optionally
    /// "-" or "+" and letters, digits and dots; at most 32 characters. Four numbers would be an
    /// IP address, and a leading letter a key or a name.
    static func version(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard (1...32).contains(t.count) else { return nil }
        let cut = t.firstIndex { $0 == "-" || $0 == "+" } ?? t.endIndex
        let core = t[..<cut].split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(core.count),
              core.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              t[cut...].unicodeScalars.allSatisfy({ $0.isASCII && (CharacterSet.alphanumerics.contains($0) || ".-+".unicodeScalars.contains($0)) })
        else { return nil }
        return t
    }

    /// A hardware model identifier: "iPhone18,2", "iPad16,3", "Mac15,6", or "arm64" for a
    /// simulator that hides its model.
    static func deviceModel(_ text: String) -> String? {
        if ["arm64", "x86_64"].contains(text) { return text }
        let parts = text.split(separator: ",")
        guard parts.count == 2, text.count <= 24,
              let letters = parts[0].firstIndex(where: \.isNumber),
              parts[0][..<letters].allSatisfy({ $0.isASCII && $0.isLetter }),
              parts[0][letters...].allSatisfy({ $0.isASCII && $0.isNumber }),
              parts[1].allSatisfy({ $0.isASCII && $0.isNumber }), !parts[1].isEmpty
        else { return nil }
        return text
    }

    /// "iOS 27.0", "iPadOS 27.1 (24B45)", "iPhone OS 18.2 (22C152)", "macOS 26.1".
    static func osVersion(_ text: String) -> String? {
        let known = ["iOS", "iPadOS", "iPhone OS", "macOS", "Mac OS X", "visionOS", "tvOS", "watchOS"]
        guard text.count <= 40, let name = known.first(where: { text.hasPrefix($0 + " ") }) else { return nil }
        let rest = text.dropFirst(name.count + 1)
        let allowed = CharacterSet(charactersIn: "0123456789.() ").union(.uppercaseLetters).union(.lowercaseLetters)
        guard rest.first?.isNumber == true, rest.unicodeScalars.allSatisfy({ $0.isASCII && allowed.contains($0) }) else { return nil }
        return text
    }

    /// A Mach-O binary's file name: "Forge", "SlicerKitOrca", "ForgeWidgets".
    static func isBinaryName(_ text: String) -> Bool {
        (1...64).contains(text.count) && text.unicodeScalars.allSatisfy {
            $0.isASCII && (CharacterSet.alphanumerics.contains($0) || "._+-".unicodeScalars.contains($0))
        }
    }
}

/// The recent contexts, newest last, so a report delivered the next day is matched with what
/// the app was doing when it happened, not when the report arrived.
public struct ContextTimeline: Sendable, Hashable, Codable {
    public private(set) var entries: [DiagnosticsContext]
    public static let capacity = 64

    public init(entries: [DiagnosticsContext] = []) {
        self.entries = Array(entries.sorted { $0.capturedAt < $1.capturedAt }.suffix(Self.capacity))
    }

    public mutating func record(_ context: DiagnosticsContext) {
        if let last = entries.last, last.withCapturedAt(context.capturedAt) == context { return }
        entries.append(context)
        if entries.count > Self.capacity { entries.removeFirst(entries.count - Self.capacity) }
    }

    /// The context in force at `date` in the given build: the newest one recorded at or before
    /// it, else the oldest one of that build. Without a date, the newest of that build.
    public func context(at date: Date?, build: String?) -> DiagnosticsContext? {
        let candidates = build.map { b in entries.filter { $0.appBuild == nil || $0.appBuild == b } } ?? entries
        guard let date else { return candidates.last }
        return candidates.last { $0.capturedAt <= date } ?? candidates.first
    }
}

extension DiagnosticsContext {
    func withCapturedAt(_ date: Date) -> DiagnosticsContext {
        var copy = self
        copy.capturedAt = date
        return copy
    }
}
