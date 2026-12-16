// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// `docs/conventions/ui.md`, bundled into the app as it is in the repo, read into topics and
/// numbered rules. The file's shape is the contract: `## Topic`, then `### N. Title`, the
/// rule's text, and a last line starting `**Check:**`. A leading `---` frontmatter block is
/// skipped.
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

    /// The bundled rules page.
    static let bundled: RulesDocument = {
        guard let url = Bundle.main.url(forResource: "ui", withExtension: "md"),
              let markdown = try? String(contentsOf: url, encoding: .utf8) else {
            return RulesDocument(title: "", introduction: "", topics: [])
        }
        return RulesDocument(markdown: markdown)
    }()

    init(title: String, introduction: String, topics: [Topic]) {
        self.title = title
        self.introduction = introduction
        self.topics = topics
    }

    init(markdown: String) {
        var title = ""
        var introduction: [String] = []
        var topics: [Topic] = []
        var topic: String?
        var rules: [Rule] = []
        var current: (number: Int, title: String, lines: [String])?

        func finishRule() {
            guard let rule = current, let topic else { return }
            var lines = rule.lines
            var check = ""
            if let index = lines.lastIndex(where: { $0.hasPrefix("**Check:**") }) {
                check = lines.remove(at: index).replacingOccurrences(of: "**Check:**", with: "")
                    .trimmingCharacters(in: .whitespaces)
            }
            let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            rules.append(Rule(number: rule.number, title: rule.title, text: text, check: check, topic: topic))
            current = nil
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
