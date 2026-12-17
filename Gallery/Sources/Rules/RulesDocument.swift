// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The UI rules, bundled into the app as they are in the repo and read into topics and numbered
/// rules. `docs/conventions/ui.md` is the index: its title and introduction head the page, and the
/// `ui-*.md` files it links, in its order, hold the rules. Each file's shape is the contract:
/// `## Topic`, then `### N. Title`, the rule's text, and a last line starting `**Check:**`. A
/// leading `---` frontmatter block is skipped, and a rule above a file's first topic goes under a
/// topic named after the file's title ("Rules" when it has none).
struct RulesDocument: Sendable {
    struct Rule: Identifiable, Sendable {
        let number: Int
        let title: String
        let text: String
        let check: String
        let topic: String
        var id: Int { number }
    }

    struct Topic: Identifiable, Sendable {
        let name: String
        let rules: [Rule]
        var id: String { name }
    }

    let title: String
    let introduction: String
    let topics: [Topic]

    var rules: [Rule] { topics.flatMap(\.rules) }

    func rule(_ number: Int) -> Rule? { rules.first { $0.number == number } }

    /// The bundled index and the rule files it links.
    static let bundled: RulesDocument = {
        guard let index = bundledPage("ui") else { return RulesDocument(title: "", introduction: "", topics: []) }
        let parts = partNames(index: index).compactMap(bundledPage)
        return RulesDocument(index: index, parts: parts)
    }()

    /// A bundled Markdown file's text, by name without its extension.
    static func bundledPage(_ name: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "md") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    /// The `ui-*.md` files an index links, by name without the extension, each once, in the order
    /// they first appear.
    static func partNames(index: String) -> [String] {
        var names: [String] = []
        for match in index.matches(of: /\]\((ui-[a-z-]+)\.md[)#]/) where !names.contains(String(match.1)) {
            names.append(String(match.1))
        }
        return names
    }

    init(title: String, introduction: String, topics: [Topic]) {
        self.title = title
        self.introduction = introduction
        self.topics = topics
    }

    /// The index's title and introduction, and the parts' topics in order; a topic that two parts
    /// share is one topic, and a topic with no rules is left out.
    init(index: String, parts: [String]) {
        let head = RulesDocument(markdown: index)
        var topics = head.topics.filter { !$0.rules.isEmpty }
        for part in parts.map(RulesDocument.init(markdown:)) {
            for topic in part.topics where !topic.rules.isEmpty {
                if let at = topics.firstIndex(where: { $0.name == topic.name }) {
                    topics[at] = Topic(name: topic.name, rules: topics[at].rules + topic.rules)
                } else {
                    topics.append(topic)
                }
            }
        }
        self.init(title: head.title, introduction: head.introduction, topics: topics)
    }

    init(markdown: String) {
        var title = ""
        var introduction: [String] = []
        var topics: [Topic] = []
        var topic: String?
        var rules: [Rule] = []
        var current: (number: Int, title: String, lines: [String])?

        func finishRule() {
            defer { current = nil }
            guard let rule = current else { return }
            var lines = rule.lines
            var check = ""
            if let index = lines.lastIndex(where: { $0.hasPrefix("**Check:**") }) {
                check = lines.remove(at: index).replacingOccurrences(of: "**Check:**", with: "")
                    .trimmingCharacters(in: .whitespaces)
            }
            let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            let name = topic ?? (title.isEmpty ? "Rules" : title)
            topic = name
            rules.append(Rule(number: rule.number, title: rule.title, text: text, check: check, topic: name))
        }

        func finishTopic() {
            finishRule()
            if let topic { topics.append(Topic(name: topic, rules: rules)) }
            rules = []
        }

        var lines = markdown.components(separatedBy: .newlines)
        if lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") {
            lines.removeSubrange(...end)
        }

        for line in lines {
            if line.hasPrefix("# ") {
                title = String(line.dropFirst(2))
            } else if line.hasPrefix("## ") {
                finishTopic()
                topic = String(line.dropFirst(3))
            } else if line.hasPrefix("### ") {
                finishRule()
                let heading = line.dropFirst(4)
                let parts = heading.split(separator: ".", maxSplits: 1)
                if parts.count == 2, let number = Int(parts[0]) {
                    current = (number, parts[1].trimmingCharacters(in: .whitespaces), [])
                }
            } else if current != nil {
                current?.lines.append(line)
            } else if topic == nil, !line.hasPrefix("**Status:**") {
                introduction.append(line)
            }
        }
        finishTopic()
        self.title = title
        self.introduction = introduction.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        self.topics = topics
    }
}
