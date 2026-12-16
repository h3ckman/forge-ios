// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The Rules tab: `docs/ui-rules.md`, grouped by topic, each rule with its number, text, the
/// entries that follow it, and the check that covers it.
struct RulesView: View {
    @State private var topic = "All"
    private let document = RulesDocument.bundled

    var body: some View {
        NavigationStack {
            List {
                if topic == "All" {
                    Section {
                        Text(LocalizedStringKey(document.introduction))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(document.topics.filter { topic == "All" || $0.name == topic }) { topic in
                    Section {
                        ForEach(topic.rules) { rule in
                            NavigationLink(value: RuleRoute(number: rule.number)) { RuleRow(rule: rule) }
                                .accessibilityIdentifier(GalleryID.rule(rule.number))
                        }
                    } header: {
                        Text(verbatim: topic.name)
                    }
                }
            }
            .navigationTitle("Rules")
            .navigationSubtitle(Text("\(document.rules.count) rules · docs/ui-rules.md"))
            .stickyBar {
                HorizontalMenu([HorizontalMenu.Item("All", title: Text("All"), count: document.rules.count)]
                               + document.topics.map { HorizontalMenu.Item($0.name, title: Text(verbatim: $0.name), count: $0.rules.count) },
                               selection: $topic)
            }
            .pageControls("Rules") {
                Picker("Topic", selection: $topic) {
                    Text("All").tag("All")
                    ForEach(document.topics) { Text(verbatim: $0.name).tag($0.name) }
                }
            }
            .ruleDestinations()
            .galleryDestinations()
        }
    }
}

/// A navigation value for a rule's page.
struct RuleRoute: Hashable {
    let number: Int
}

extension View {
    /// The rule pages a stack can push.
    func ruleDestinations() -> some View {
        navigationDestination(for: RuleRoute.self) { route in
            if let rule = RulesDocument.bundled.rule(route.number) { RulePage(rule: rule) }
        }
    }
}

private struct RuleRow: View {
    let rule: RulesDocument.Rule

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
            Text(rule.number, format: .number)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.tint)
                .frame(minWidth: 28, alignment: .trailing)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(verbatim: rule.title).font(.headline)
                Text(LocalizedStringKey(rule.text)).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
        }
    }
}

/// One rule: its text, its check, and the entries that follow it.
struct RulePage: View {
    let rule: RulesDocument.Rule

    var body: some View {
        let entries = Registry.entries(following: rule.number)
        List {
            Section {
                Text(LocalizedStringKey(rule.text))
            } header: {
                Text(verbatim: rule.topic)
            }
            Section("Check") {
                Label {
                    Text(LocalizedStringKey(rule.check))
                } icon: {
                    Image(systemName: rule.check.contains("(0c)") ? "clock" : "checkmark.circle")
                }
            }
            Section {
                if entries.isEmpty {
                    Text("No entry cites this rule yet.").foregroundStyle(.secondary)
                }
                ForEach(entries) { entry in
                    NavigationLink(value: EntryRoute(id: entry.id)) {
                        Label { Text(entry.name) } icon: { IconTile(systemImage: entry.group.systemImage, color: entry.group.color, size: .small) }
                    }
                }
            } header: {
                Text("Followed by \(entries.count) entries")
            }
        }
        .navigationTitle(Text(verbatim: "\(rule.number). \(rule.title)"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The rules an entry follows, for its context menu's Show Rules.
struct RulesList: View {
    let numbers: [Int]
    private let document = RulesDocument.bundled

    var body: some View {
        List(numbers.compactMap(document.rule)) { rule in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(verbatim: "\(rule.number). \(rule.title)").font(.headline)
                Text(LocalizedStringKey(rule.text)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

/// A rule as a chip; tap it for its text in a popover (a sheet on iPhone).
struct RuleChip: View {
    let number: Int
    @State private var shows = false

    var body: some View {
        let rule = RulesDocument.bundled.rule(number)
        Button {
            shows = true
        } label: {
            Text(verbatim: "\(number) · \(rule?.title ?? "")")
                .font(.subheadline)
                .lineLimit(1)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .accessibilityIdentifier(GalleryID.rule(number))
        .popover(isPresented: $shows) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(verbatim: "\(number). \(rule?.title ?? "")").font(.headline)
                Text(LocalizedStringKey(rule?.text ?? ""))
                if let check = rule?.check, !check.isEmpty {
                    Label { Text(LocalizedStringKey(check)) } icon: { Image(systemName: "checkmark.shield") }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(Tokens.Spacing.l)
            .frame(idealWidth: 360)
            .presentationCompactAdaptation(.popover)
        }
    }
}
