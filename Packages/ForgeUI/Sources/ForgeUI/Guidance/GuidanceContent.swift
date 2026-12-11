// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

// Guidance as data (forge D-49): tips, assistants, and help pages written once in forge
// `design/guidance/` and rendered natively. Format: forge `design/guidance/README.md`.

/// Text from the String Catalog: its key, and the English used until the catalog has it.
public struct GuidanceText: Decodable, Hashable, Sendable {
    public var key: String
    public var defaultValue: String

    public init(key: String, default defaultValue: String) {
        self.key = key
        self.defaultValue = defaultValue
    }

    private enum CodingKeys: String, CodingKey { case key, defaultValue = "default" }

    /// The text in the user's language.
    public func resolved(in bundle: Bundle = .main) -> String {
        bundle.localizedString(forKey: key, value: defaultValue, table: nil)
    }
}

/// A button on a tip: open a help page, start an assistant, or ask the app to do something.
public struct GuidanceAction: Decodable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: GuidanceText
    /// A help topic to open.
    public var help: String?
    /// An assistant to start.
    public var assistant: String?
    /// An app action, by name, that the app performs (`Guidance.performAction`).
    public var perform: String?

    public init(id: String, title: GuidanceText, help: String? = nil, assistant: String? = nil, perform: String? = nil) {
        self.id = id
        self.title = title
        self.help = help
        self.assistant = assistant
        self.perform = perform
    }
}

/// One step of an assistant: check, explain, and offer to do it, show how, or skip.
public struct AssistantStep: Decodable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: GuidanceText
    public var message: GuidanceText
    /// A fact that is true when the step is already done; the step shows as done.
    public var check: String?
    /// An app action that does the step ("Do it for me").
    public var doIt: String?
    /// A help topic that shows how ("Show me how").
    public var help: String?
    public var skippable: Bool

    public init(id: String, title: GuidanceText, message: GuidanceText, check: String? = nil, doIt: String? = nil,
                help: String? = nil, skippable: Bool = true) {
        self.id = id
        self.title = title
        self.message = message
        self.check = check
        self.doIt = doIt
        self.help = help
        self.skippable = skippable
    }

    private enum CodingKeys: String, CodingKey { case id, title, message, check, doIt, help, skippable }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), title: try c.decode(GuidanceText.self, forKey: .title),
                  message: try c.decode(GuidanceText.self, forKey: .message),
                  check: try c.decodeIfPresent(String.self, forKey: .check),
                  doIt: try c.decodeIfPresent(String.self, forKey: .doIt),
                  help: try c.decodeIfPresent(String.self, forKey: .help),
                  skippable: try c.decodeIfPresent(Bool.self, forKey: .skippable) ?? true)
    }
}

/// A tip or an assistant.
public struct GuidanceEntry: Decodable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Decodable, Sendable { case tip, assistant }

    public var id: String
    public var kind: Kind
    public var title: GuidanceText
    public var message: GuidanceText?
    /// An SF Symbol on Apple platforms.
    public var symbol: String?
    /// When it may show; always when absent.
    public var when: GuidanceRule?
    /// How many times a tip may show before it stops; once when absent.
    public var maxDisplayCount: Int?
    public var actions: [GuidanceAction]
    /// The help topic it links to.
    public var help: String?
    /// An assistant's steps.
    public var steps: [AssistantStep]

    public init(id: String, kind: Kind, title: GuidanceText, message: GuidanceText? = nil, symbol: String? = nil,
                when: GuidanceRule? = nil, maxDisplayCount: Int? = nil, actions: [GuidanceAction] = [],
                help: String? = nil, steps: [AssistantStep] = []) {
        self.id = id
        self.kind = kind
        self.title = title
        self.message = message
        self.symbol = symbol
        self.when = when
        self.maxDisplayCount = maxDisplayCount
        self.actions = actions
        self.help = help
        self.steps = steps
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, title, message, symbol, when, maxDisplayCount, actions, help, steps
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), kind: try c.decode(Kind.self, forKey: .kind),
                  title: try c.decode(GuidanceText.self, forKey: .title),
                  message: try c.decodeIfPresent(GuidanceText.self, forKey: .message),
                  symbol: try c.decodeIfPresent(String.self, forKey: .symbol),
                  when: try c.decodeIfPresent(GuidanceRule.self, forKey: .when),
                  maxDisplayCount: try c.decodeIfPresent(Int.self, forKey: .maxDisplayCount),
                  actions: try c.decodeIfPresent([GuidanceAction].self, forKey: .actions) ?? [],
                  help: try c.decodeIfPresent(String.self, forKey: .help),
                  steps: try c.decodeIfPresent([AssistantStep].self, forKey: .steps) ?? [])
    }
}

/// A help page: one Markdown file per topic; its first `# ` heading is the title.
public struct HelpPage: Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var markdown: String

    public init(id: String, markdown: String) {
        self.id = id
        self.markdown = markdown
        let heading = markdown.split(separator: "\n").first { $0.hasPrefix("# ") }
        title = heading.map { String($0.dropFirst(2)).trimmingCharacters(in: .whitespaces) } ?? id
    }
}

/// Every tip, assistant, and help page the app has.
public struct GuidanceContent: Sendable {
    public var entries: [String: GuidanceEntry]
    public var helpPages: [String: HelpPage]

    public init(entries: [GuidanceEntry] = [], helpPages: [HelpPage] = []) {
        self.entries = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.helpPages = Dictionary(helpPages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Reads a guidance folder: `*.json` entries, and `help/*.md` pages.
    public static func load(from directory: URL) throws -> GuidanceContent {
        let files = FileManager.default
        let decoder = JSONDecoder()
        let entries = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { try decoder.decode(GuidanceEntry.self, from: Data(contentsOf: $0)) }
        let helpDirectory = directory.appendingPathComponent("help")
        let pages = try ((try? files.contentsOfDirectory(at: helpDirectory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "md" }
            .map { HelpPage(id: $0.deletingPathExtension().lastPathComponent, markdown: try String(contentsOf: $0, encoding: .utf8)) }
        return GuidanceContent(entries: entries, helpPages: pages)
    }

    /// The app's own guidance: the `Guidance` folder in its bundle, or nothing.
    public static func bundled(in bundle: Bundle = .main) -> GuidanceContent {
        guard let url = bundle.url(forResource: "Guidance", withExtension: nil) else { return GuidanceContent() }
        return (try? load(from: url)) ?? GuidanceContent()
    }

    /// Problems a content check should catch: links to missing pages or assistants, tips
    /// with steps, assistants without them.
    public func problems() -> [String] {
        var problems: [String] = []
        for entry in entries.values.sorted(by: { $0.id < $1.id }) {
            let helps = [entry.help] + entry.actions.map(\.help) + entry.steps.map(\.help)
            for topic in helps.compactMap({ $0 }) where helpPages[topic] == nil {
                problems.append("\(entry.id) links to help page \(topic), which doesn't exist")
            }
            for action in entry.actions {
                if let id = action.assistant, entries[id]?.kind != .assistant {
                    problems.append("\(entry.id) starts assistant \(id), which doesn't exist")
                }
                if [action.help, action.assistant, action.perform].compactMap({ $0 }).count != 1 {
                    problems.append("\(entry.id) action \(action.id) needs exactly one of help, assistant, perform")
                }
            }
            switch entry.kind {
            case .tip where !entry.steps.isEmpty: problems.append("\(entry.id) is a tip with steps")
            case .assistant where entry.steps.isEmpty: problems.append("\(entry.id) is an assistant without steps")
            default: break
            }
        }
        return problems
    }
}
