// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

// Every tab works on its own (D-36): until it's built or set up, it explains what it does
// and offers the one step that gets it going. No tab requires another.

struct DiscoverView: View {
    @State private var router = AppRouter.shared

    var body: some View {
        ContentUnavailableView {
            Label("Find something to print", systemImage: "sparkles")
        } description: {
            Text("Featured models and Thingforge Originals will show here. For now, open a model from your projects, or make one in Create.")
        } actions: {
            Button("Open Projects") { router.tab = .projects }
                .buttonStyle(.borderedProminent)
            Button("Make a Model") { router.tab = .create }
        }
        .safeAreaInset(edge: .top) {
            GuideTipView("tour.start").padding(.horizontal, Tokens.Spacing.l)
        }
    }
}

/// Search across Forge. Help pages are what it searches today; until there's a query it
/// lists them as suggestions rather than saying nothing was found.
struct SearchView: View {
    @Environment(\.appGuides) private var guides
    @State private var query = ""

    private var pages: [HelpPage] {
        (guides.map { Array($0.content.helpPages.values) } ?? []).sorted { $0.title < $1.title }
    }

    private var matches: [HelpPage] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return pages }
        return pages.filter { $0.title.localizedCaseInsensitiveContains(query) || $0.markdown.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List {
            if !matches.isEmpty {
                Section(query.isEmpty ? "Help topics" : "Help") {
                    ForEach(matches) { page in
                        NavigationLink { HelpView(page) } label: { Label(page.title, systemImage: "book") }
                    }
                }
            }
        }
        .overlay {
            if matches.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView("Search Thingforge", systemImage: "magnifyingglass",
                                           description: Text("Find help on slicing, printers, projects and AI."))
                } else {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search help")
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appGuides) private var guides
    @Environment(\.aiServices) private var ai
    @State private var showingWelcome = false
    @State private var demo = DemoMode.shared
    var body: some View {
        NavigationStack {
            Form {
                Section("Printer") {
                    NavigationLink("Printers") { PrinterListView() }
                    NavigationLink("Notifications") { NotificationSettingsView() }
                }
                if let ai {
                    Section {
                        NavigationLink { AISettingsView(ai: ai) } label: {
                            LabeledContent("AI", value: ai.choice.title)
                        }
                    } footer: {
                        Text("On device by default: Apple's model or Thingforge's own. Your own Claude account is opt-in.")
                    }
                }
                if let guides {
                    @Bindable var guides = guides
                    Section {
                        Toggle("Show tips", isOn: $guides.showsTips)
                        NavigationLink("Help pages") { HelpLibraryView(Array(guides.content.helpPages.values)) }
                        if guides.walkthrough(ForgeGuides.welcomeID) != nil {
                            Button("Welcome to Thingforge", systemImage: "hand.wave") { showingWelcome = true }
                        }
                    } header: {
                        Text("Help")
                    } footer: {
                        Text("Tips appear once, when they're useful. What they react to stays on this device.")
                    }
                }
                Section {
                    Toggle("Demo mode", isOn: $demo.isOn)
                } footer: {
                    Text("Sample projects and a simulated printer, to try Thingforge without a printer. Your own printers and projects come back when you turn it off.")
                }
                DeveloperSettingsSection()
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
                    Link("Source code (AGPL-3.0)", destination: URL(string: "https://github.com/h3ckman/forge-ios")!)
                    NavigationLink("Licenses") { LicensesView() }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            // Section headers stop at the bar instead of showing through it as they scroll.
            .scrollEdgeEffectStyle(.hard, for: .top)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fullScreenCover(isPresented: $showingWelcome) {
                if let welcome = guides?.walkthrough(ForgeGuides.welcomeID) {
                    WalkthroughSheet(welcome, detents: [.large])
                }
            }
        }
    }
}
