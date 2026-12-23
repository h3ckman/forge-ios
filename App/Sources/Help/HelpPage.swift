// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// A help topic: the name of its Markdown file in the app's `Help` folder (`App/Resources/Help`).
struct HelpTopic: RawRepresentable, Hashable, Sendable {
    let rawValue: String

    static let ai = HelpTopic(rawValue: "ai")
    static let appearance = HelpTopic(rawValue: "appearance")
    static let generators = HelpTopic(rawValue: "generators")
    static let gettingStarted = HelpTopic(rawValue: "getting-started")
    static let measuring = HelpTopic(rawValue: "measuring")
    static let plate = HelpTopic(rawValue: "plate")
    static let printerDoctor = HelpTopic(rawValue: "printer-doctor")
    static let printers = HelpTopic(rawValue: "printers")
    static let privacy = HelpTopic(rawValue: "privacy")
    static let projectsFolder = HelpTopic(rawValue: "projects-folder")
    static let slicing = HelpTopic(rawValue: "slicing")
    static let words = HelpTopic(rawValue: "words")
    static let zeroconf = HelpTopic(rawValue: "zeroconf")
}

/// A help page: one Markdown file per topic; its first `# ` heading is the title. Pages use
/// headings, paragraphs, `-` and `1.` lists, inline emphasis and links; a
/// `forge-help://<topic>` link opens another page.
struct HelpPage: Hashable, Identifiable, Sendable {
    let topic: HelpTopic
    let title: String
    let markdown: String

    var id: String { topic.rawValue }

    init(topic: HelpTopic, markdown: String) {
        self.topic = topic
        self.markdown = markdown
        let heading = markdown.split(separator: "\n").first { $0.hasPrefix("# ") }
        title = heading.map { String($0.dropFirst(2)).trimmingCharacters(in: .whitespaces) } ?? topic.rawValue
    }

    /// The page for a topic, if the app has one.
    init?(_ topic: HelpTopic) {
        guard let page = Self.all.first(where: { $0.topic == topic }) else { return nil }
        self = page
    }

    /// The topics this page links to with `forge-help://topic`, in order.
    var links: [HelpTopic] {
        markdown.matches(of: /forge-help:\/\/([A-Za-z0-9._-]+)/).map { HelpTopic(rawValue: String($0.output.1)) }
    }

    /// Every page the app has, by title.
    static let all: [HelpPage] = Bundle.main.url(forResource: "Help", withExtension: nil).map(load) ?? []

    static func load(from directory: URL) -> [HelpPage] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "md" }
            .compactMap { url in
                (try? String(contentsOf: url, encoding: .utf8)).map {
                    HelpPage(topic: HelpTopic(rawValue: url.deletingPathExtension().lastPathComponent), markdown: $0)
                }
            }
            .sorted { $0.title < $1.title }
    }
}
