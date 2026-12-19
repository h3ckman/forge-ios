// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Search: scopes (All · Native · Kit · Scenes · Rules), tokens for exact searches
/// (`group:`, `status:`, `layer:`, `rule:`), recent searches and suggestions before you type,
/// and results grouped by layer with the matching words highlighted.
struct SearchView: View {
    enum Scope: String, CaseIterable, Identifiable {
        case all, native, kit, scenes, rules
        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .all: "All"
            case .native: "Native"
            case .kit: "Kit"
            case .scenes: "Scenes"
            case .rules: "Rules"
            }
        }
    }

    @Environment(GalleryLibrary.self) private var library
    @Environment(GalleryRouter.self) private var router
    @Environment(SearchState.self) private var search
    @Environment(\.tintColor) private var tintColor
    private var text: String { search.text }
    private var tokens: [SearchToken] { search.tokens }
    private var scope: Scope { search.scope }

    private static let suggestions = ["Sheets", "Drafts", "Glass", "Tab bar", "Menus"]

    var body: some View {
        @Bindable var router = router
        @Bindable var search = search
        NavigationStack(path: $router.searchPath) {
            content
                .navigationTitle("Search")
                .modifier(search.field(.page))
                .searchScopes($search.scope, activation: .onSearchPresentation) {
                    ForEach(Scope.allCases) { Text($0.name).tag($0) }
                }
                .searchSuggestions {
                    if text.isEmpty && tokens.isEmpty {
                        ForEach(SearchToken.examples) { token in
                            Label { Text(verbatim: token.text) } icon: { Image(systemName: token.kind.systemImage) }
                                .searchCompletion(token)
                        }
                    }
                }
                .onChange(of: search.text) { _, typed in
                    if let token = SearchToken(typed: typed) {
                        search.tokens.append(token)
                        search.text = ""
                    }
                }
                .onSubmit(of: .search) { library.remember(search: text) }
                .galleryDestinations()
                .ruleDestinations()
        }
    }

    @ViewBuilder private var content: some View {
        if text.isEmpty && tokens.isEmpty {
            List {
                if !library.recentSearches.isEmpty {
                    Section("Recent") {
                        ForEach(library.recentSearches, id: \.self) { recent in
                            Button { self.search.text = recent } label: {
                                Label { Text(verbatim: recent) } icon: { Image(systemName: "clock.arrow.circlepath") }
                            }
                        }
                    }
                }
                Section("Suggestions") {
                    ForEach(Self.suggestions, id: \.self) { suggestion in
                        Button { search.text = suggestion } label: {
                            Label { Text(verbatim: suggestion) } icon: { Image(systemName: "magnifyingglass") }
                        }
                    }
                }
                Section("Browse by Group") {
                    ForEach(EntryGroup.allCases) { group in
                        Button { search.tokens = [SearchToken(kind: .group, value: group.rawValue)] } label: {
                            Label { Text(group.name) } icon: { IconTile(systemImage: group.systemImage, color: group.color, size: .small) }
                        }
                    }
                }
            }
            .tint(.primary)
        } else if scope == .rules {
            let rules = matchingRules
            if rules.isEmpty {
                ContentUnavailableView.search(text: text)
            } else {
                List(rules) { rule in
                    NavigationLink(value: RuleRoute(number: rule.number)) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(highlighted("\(rule.number). \(rule.title)")).font(.headline)
                            Text(highlighted(rule.text)).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                        }
                    }
                }
            }
        } else {
            let entries = matchingEntries
            if entries.isEmpty {
                ContentUnavailableView.search(text: text)
            } else {
                List {
                    ForEach(Layer.allCases) { layer in
                        let found = entries.filter { $0.layer == layer }
                        if !found.isEmpty {
                            Section {
                                ForEach(found) { entry in
                                    NavigationLink(value: EntryRoute(id: entry.id)) {
                                        HStack(spacing: Tokens.Spacing.m) {
                                            IconTile(systemImage: entry.group.systemImage, color: entry.group.color, size: .small)
                                            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                                Text(highlighted(String(localized: entry.name))).font(.headline)
                                                Text(highlighted(String(localized: entry.summary)))
                                                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                                            }
                                        }
                                    }
                                    .accessibilityIdentifier("search.result.\(entry.id)")
                                }
                            } header: {
                                Text("\(Text(layer.name)) · \(found.count)")
                            }
                        }
                    }
                }
            }
        }
    }

    private var words: [String] {
        text.lowercased().split(separator: " ").map(String.init)
    }

    private var matchingEntries: [GalleryEntry] {
        Registry.all.filter { entry in
            switch scope {
            case .all, .rules: true
            case .native: entry.layer == .native
            case .kit: entry.layer == .component || entry.layer == .pattern
            case .scenes: entry.layer == .scene
            }
        }
        .filter { entry in tokens.allSatisfy { $0.matches(entry) } }
        .filter { entry in
            let haystack = [String(localized: entry.name), String(localized: entry.summary), entry.id,
                            String(localized: entry.group.name), entry.builtFrom.joined(separator: " "),
                            entry.status == .draft ? "drafts" : ""].joined(separator: " ").lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }
    }

    private var matchingRules: [RulesDocument.Rule] {
        RulesDocument.bundled.rules.filter { rule in
            let ruleTokens = tokens.filter { $0.kind == .rule }
            if !ruleTokens.isEmpty, !ruleTokens.contains(where: { $0.value == String(rule.number) }) { return false }
            let haystack = "\(rule.number) \(rule.title) \(rule.text) \(rule.topic)".lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }
    }

    /// `string` with the words being searched for in bold and the tint.
    private func highlighted(_ string: String) -> AttributedString {
        var attributed = AttributedString(string)
        let lowered = string.lowercased()
        for word in words where !word.isEmpty {
            var start = lowered.startIndex
            while let range = lowered.range(of: word, range: start..<lowered.endIndex) {
                let from = lowered.distance(from: lowered.startIndex, to: range.lowerBound)
                let length = lowered.distance(from: range.lowerBound, to: range.upperBound)
                let lower = attributed.index(attributed.startIndex, offsetByCharacters: from)
                let upper = attributed.index(lower, offsetByCharacters: length)
                attributed[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
                attributed[lower..<upper].foregroundColor = tintColor
                start = range.upperBound
            }
        }
        return attributed
    }
}

/// What's being searched for: the field, its tokens and its scope. The shell owns it, because
/// at compact width iOS puts the Search tab in its own circle, and turns it into the field, only
/// when the tab view itself is searchable; at regular width the Search page carries the field.
@Observable @MainActor final class SearchState {
    var text = ""
    var tokens: [SearchToken] = []
    var scope = SearchView.Scope.all

    /// The Gallery's field in `place`, with its tokens (`ShellSearchField`).
    func field(_ place: SearchFieldPlace) -> some ViewModifier {
        @Bindable var search = self
        return ShellSearchField(place: place, text: $search.text, tokens: $search.tokens,
                                prompt: Text("Entries, rules, group:, rule:7")) { token in
            Label { Text(verbatim: token.text) } icon: { Image(systemName: token.kind.systemImage) }
        }
    }
}

/// An exact search: `group:menusAndPickers`, `status:draft`, `layer:native` or `rule:7`.
struct SearchToken: Identifiable, Hashable {
    enum Kind: String, CaseIterable {
        case group, status, layer, rule
        var systemImage: String {
            switch self {
            case .group: "square.stack"
            case .status: "checkmark.seal"
            case .layer: "square.3.layers.3d"
            case .rule: "list.number"
            }
        }
    }

    let kind: Kind
    let value: String
    var id: String { text }
    var text: String { "\(kind.rawValue):\(value)" }

    init(kind: Kind, value: String) {
        self.kind = kind
        self.value = value
    }

    /// A token from what was typed, once it ends with a space: "rule:7 ".
    init?(typed: String) {
        guard typed.hasSuffix(" ") else { return nil }
        let parts = typed.trimmingCharacters(in: .whitespaces).split(separator: ":", maxSplits: 1)
        guard parts.count == 2, let kind = Kind(rawValue: parts[0].lowercased()), !parts[1].isEmpty else { return nil }
        self.init(kind: kind, value: String(parts[1]))
    }

    func matches(_ entry: GalleryEntry) -> Bool {
        let value = value.lowercased()
        switch kind {
        case .group: return entry.group.rawValue.lowercased().hasPrefix(value)
            || String(localized: entry.group.name).lowercased().hasPrefix(value)
        case .status: return entry.status.rawValue.lowercased().hasPrefix(value)
        case .layer: return entry.layer.rawValue.lowercased().hasPrefix(value)
        case .rule: return Int(value).map(entry.rules.contains) ?? false
        }
    }

    static let examples = [SearchToken(kind: .rule, value: "33"), SearchToken(kind: .status, value: "draft"),
                           SearchToken(kind: .layer, value: "component"), SearchToken(kind: .group, value: "presentations")]
}
