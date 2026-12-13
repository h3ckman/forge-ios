// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

// AppGuides as data (forge D-49): tips, walkthroughs, and help pages written once in forge
// `design/app-guides/` and rendered natively. Format: forge `design/app-guides/README.md`.

extension Bundle {
    /// ForgeUI's own resources: the String Catalog and the guides content.
    static var forgeUI: Bundle { .module }
}

/// Text from the String Catalog: its key, and the English used until the catalog has it.
public struct GuideText: Decodable, Hashable, Sendable {
    public var key: String
    public var defaultValue: String

    public init(key: String, default defaultValue: String) {
        self.key = key
        self.defaultValue = defaultValue
    }

    private enum CodingKeys: String, CodingKey { case key, defaultValue = "default" }

    /// The text in the user's language, from ForgeUI's String Catalog, where
    /// `sync-app-guides.py` puts every guides string.
    public func resolved() -> String { resolved(in: .module) }

    public func resolved(in bundle: Bundle) -> String {
        bundle.localizedString(forKey: key, value: defaultValue, table: nil)
    }
}

/// A button on a tip: open a help page, start a walkthrough, or ask the app to do something.
public struct GuideAction: Decodable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: GuideText
    /// A help topic to open.
    public var help: String?
    /// A walkthrough to start.
    public var walkthrough: String?
    /// An app action, by name, that the app performs (`AppGuides.performAction`).
    public var perform: String?

    public init(id: String, title: GuideText, help: String? = nil, walkthrough: String? = nil, perform: String? = nil) {
        self.id = id
        self.title = title
        self.help = help
        self.walkthrough = walkthrough
        self.perform = perform
    }

}

/// One answer to a step's question ("Where should AI run?"). Picking it runs its app action
/// or opens the app's screen for it; once that works, the step's `choiceFact` records the
/// choice's id and the walkthrough moves on.
public struct GuideChoice: Decodable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: GuideText
    public var message: GuideText?
    public var symbol: String?
    /// An app action that applies the choice (`AppGuides.performAction`).
    public var perform: String?
    /// An app screen, by name, that completes the choice (`AppGuides.destination`): a printer
    /// form, a folder picker. The choice counts once that screen says it's done.
    public var opens: String?
    /// A fact whose text the app sets and the choice shows, such as a download size.
    public var detail: String?
    /// When the choice is offered; always when absent.
    public var when: GuideRule?

    public init(id: String, title: GuideText, message: GuideText? = nil, symbol: String? = nil,
                perform: String? = nil, opens: String? = nil, detail: String? = nil, when: GuideRule? = nil) {
        self.id = id
        self.title = title
        self.message = message
        self.symbol = symbol
        self.perform = perform
        self.opens = opens
        self.detail = detail
        self.when = when
    }
}

/// One step of a walkthrough: check, explain, and offer to do it, show how, or skip; or
/// ask a question with choices; or just say something and move on.
/// One thing the app does, on a hero step: a symbol, a bold title and one line.
public struct WalkthroughRow: Decodable, Hashable, Sendable {
    public var symbol: String
    public var title: GuideText
    public var message: GuideText

    public init(symbol: String, title: GuideText, message: GuideText) {
        self.symbol = symbol
        self.title = title
        self.message = message
    }
}

public struct WalkthroughStep: Decodable, Hashable, Sendable, Identifiable {
    /// How a step looks: a step in the flow, or the full-screen opening of a walkthrough
    /// like the welcome (large title, the walkthrough's mark, big buttons).
    public enum Style: String, Decodable, Sendable { case standard, hero }

    public var id: String
    public var style: Style
    /// A short line with the step's symbol, such as "Runs on your device" (hero steps).
    public var badge: GuideText?
    /// What the app does, as rows under a hero step's title; its message shows under them.
    public var rows: [WalkthroughRow]
    public var title: GuideText
    public var message: GuideText
    public var symbol: String?
    /// A fact that is true when the step is already done; the step shows as done.
    public var check: String?
    /// An app action that does the step ("Do it for me").
    public var doIt: String?
    /// A help topic that shows how ("Show me how").
    public var help: String?
    public var skippable: Bool
    /// The title of a button that just moves on: for a step that only explains.
    public var next: GuideText?
    /// The answers to pick from; `choiceFact` records the one picked.
    public var choices: [GuideChoice]
    public var choiceFact: String?
    /// A line under the step, such as where to change it later.
    public var footer: GuideText?
    /// When the step is part of the walkthrough; always when absent. A step for a feature
    /// that isn't there yet stays out this way.
    public var when: GuideRule?

    public init(id: String, style: Style = .standard, badge: GuideText? = nil, rows: [WalkthroughRow] = [],
                title: GuideText, message: GuideText,
                symbol: String? = nil, check: String? = nil,
                doIt: String? = nil, help: String? = nil, skippable: Bool = true, next: GuideText? = nil,
                choices: [GuideChoice] = [], choiceFact: String? = nil, footer: GuideText? = nil,
                when: GuideRule? = nil) {
        self.id = id
        self.style = style
        self.badge = badge
        self.rows = rows
        self.title = title
        self.message = message
        self.symbol = symbol
        self.check = check
        self.doIt = doIt
        self.help = help
        self.skippable = skippable
        self.next = next
        self.choices = choices
        self.choiceFact = choiceFact
        self.footer = footer
        self.when = when
    }

    private enum CodingKeys: String, CodingKey {
        case id, style, badge, rows, title, message, symbol, check, doIt, help, skippable, next, choices, choiceFact, footer, when
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id),
                  style: try c.decodeIfPresent(Style.self, forKey: .style) ?? .standard,
                  badge: try c.decodeIfPresent(GuideText.self, forKey: .badge),
                  rows: try c.decodeIfPresent([WalkthroughRow].self, forKey: .rows) ?? [],
                  title: try c.decode(GuideText.self, forKey: .title),
                  message: try c.decode(GuideText.self, forKey: .message),
                  symbol: try c.decodeIfPresent(String.self, forKey: .symbol),
                  check: try c.decodeIfPresent(String.self, forKey: .check),
                  doIt: try c.decodeIfPresent(String.self, forKey: .doIt),
                  help: try c.decodeIfPresent(String.self, forKey: .help),
                  skippable: try c.decodeIfPresent(Bool.self, forKey: .skippable) ?? true,
                  next: try c.decodeIfPresent(GuideText.self, forKey: .next),
                  choices: try c.decodeIfPresent([GuideChoice].self, forKey: .choices) ?? [],
                  choiceFact: try c.decodeIfPresent(String.self, forKey: .choiceFact),
                  footer: try c.decodeIfPresent(GuideText.self, forKey: .footer),
                  when: try c.decodeIfPresent(GuideRule.self, forKey: .when))
    }
}

/// A tip or a walkthrough.
public struct GuideEntry: Decodable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Decodable, Sendable { case tip, walkthrough }

    public var id: String
    public var kind: Kind
    public var title: GuideText
    public var message: GuideText?
    /// An SF Symbol on Apple platforms.
    public var symbol: String?
    /// When it may show; always when absent.
    public var when: GuideRule?
    /// How many times a tip may show before it stops; once when absent.
    public var maxDisplayCount: Int?
    public var actions: [GuideAction]
    /// The help topic it links to.
    public var help: String?
    /// A walkthrough's steps.
    public var steps: [WalkthroughStep]
    /// A walkthrough's way out on its first step, such as "Just start": it closes at once.
    public var finishEarly: GuideText?
    /// A walkthrough's line above the summary at the end.
    public var outro: GuideText?
    /// A walkthrough's line under the summary at the end, such as where new projects save.
    public var footer: GuideText?

    public init(id: String, kind: Kind, title: GuideText, message: GuideText? = nil, symbol: String? = nil,
                when: GuideRule? = nil, maxDisplayCount: Int? = nil, actions: [GuideAction] = [],
                help: String? = nil, steps: [WalkthroughStep] = [], finishEarly: GuideText? = nil,
                outro: GuideText? = nil, footer: GuideText? = nil) {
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
        self.finishEarly = finishEarly
        self.outro = outro
        self.footer = footer
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, title, message, symbol, when, maxDisplayCount, actions, help, steps, finishEarly, outro, footer
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), kind: try c.decode(Kind.self, forKey: .kind),
                  title: try c.decode(GuideText.self, forKey: .title),
                  message: try c.decodeIfPresent(GuideText.self, forKey: .message),
                  symbol: try c.decodeIfPresent(String.self, forKey: .symbol),
                  when: try c.decodeIfPresent(GuideRule.self, forKey: .when),
                  maxDisplayCount: try c.decodeIfPresent(Int.self, forKey: .maxDisplayCount),
                  actions: try c.decodeIfPresent([GuideAction].self, forKey: .actions) ?? [],
                  help: try c.decodeIfPresent(String.self, forKey: .help),
                  steps: try c.decodeIfPresent([WalkthroughStep].self, forKey: .steps) ?? [],
                  finishEarly: try c.decodeIfPresent(GuideText.self, forKey: .finishEarly),
                  outro: try c.decodeIfPresent(GuideText.self, forKey: .outro),
                  footer: try c.decodeIfPresent(GuideText.self, forKey: .footer))
    }

    /// Every piece of text it shows, for the String Catalog check.
    public var texts: [GuideText] {
        var texts = [title] + [message, finishEarly, outro, footer].compactMap { $0 } + actions.map(\.title)
        for step in steps {
            texts += [step.title, step.message] + [step.badge, step.next, step.footer].compactMap { $0 }
            for row in step.rows { texts += [row.title, row.message] }
            for choice in step.choices { texts += [choice.title] + [choice.message].compactMap { $0 } }
        }
        return texts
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

    /// The topics this page links to with `forge-help://topic`, in order.
    public var links: [String] {
        markdown.matches(of: /forge-help:\/\/([A-Za-z0-9._-]+)/).map { String($0.output.1) }
    }
}

/// Every tip, walkthrough, and help page the app has.
public struct GuideContent: Sendable {
    public var entries: [String: GuideEntry]
    public var helpPages: [String: HelpPage]

    public init(entries: [GuideEntry] = [], helpPages: [HelpPage] = []) {
        self.entries = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.helpPages = Dictionary(helpPages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Reads a guides folder: `*.json` entries, and `help/*.md` pages.
    public static func load(from directory: URL) throws -> GuideContent {
        let files = FileManager.default
        let decoder = JSONDecoder()
        let entries = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { try decoder.decode(GuideEntry.self, from: Data(contentsOf: $0)) }
        let helpDirectory = directory.appendingPathComponent("help")
        let pages = try ((try? files.contentsOfDirectory(at: helpDirectory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "md" }
            .map { HelpPage(id: $0.deletingPathExtension().lastPathComponent, markdown: try String(contentsOf: $0, encoding: .utf8)) }
        return GuideContent(entries: entries, helpPages: pages)
    }

    /// Forge's guides: the `AppGuides` folder that `sync-app-guides.py` copies from forge
    /// `design/app-guides/` into this package, or nothing.
    public static func bundled() -> GuideContent { bundled(in: .module) }

    public static func bundled(in bundle: Bundle) -> GuideContent {
        guard let url = bundle.url(forResource: "AppGuides", withExtension: nil) else { return GuideContent() }
        return (try? load(from: url)) ?? GuideContent()
    }

    /// Problems a content check should catch: links (from entries and from help pages) to
    /// missing pages or walkthroughs, tips
    /// with steps, walkthroughs without them, choices without a fact to record them.
    public func problems() -> [String] {
        var problems: [String] = []
        for entry in entries.values.sorted(by: { $0.id < $1.id }) {
            let helps = [entry.help] + entry.actions.map(\.help) + entry.steps.map(\.help)
            for topic in helps.compactMap({ $0 }) where helpPages[topic] == nil {
                problems.append("\(entry.id) links to help page \(topic), which doesn't exist")
            }
            for action in entry.actions {
                if let id = action.walkthrough, entries[id]?.kind != .walkthrough {
                    problems.append("\(entry.id) starts walkthrough \(id), which doesn't exist")
                }
                if [action.help, action.walkthrough, action.perform].compactMap({ $0 }).count != 1 {
                    problems.append("\(entry.id) action \(action.id) needs exactly one of help, walkthrough, perform")
                }
            }
            for step in entry.steps where !step.choices.isEmpty {
                if step.choiceFact == nil { problems.append("\(entry.id) step \(step.id) has choices but no choiceFact") }
                for choice in step.choices where choice.perform != nil && choice.opens != nil {
                    problems.append("\(entry.id) choice \(choice.id) has both perform and opens")
                }
            }
            switch entry.kind {
            case .tip where !entry.steps.isEmpty: problems.append("\(entry.id) is a tip with steps")
            case .walkthrough where entry.steps.isEmpty: problems.append("\(entry.id) is a walkthrough without steps")
            default: break
            }
        }
        for page in helpPages.values.sorted(by: { $0.id < $1.id }) {
            for topic in page.links where helpPages[topic] == nil {
                problems.append("help page \(page.id) links to help page \(topic), which doesn't exist")
            }
        }
        return problems
    }
}
