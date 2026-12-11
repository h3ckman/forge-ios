// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

// Every tab works on its own (D-36): until it's built or set up, it explains what it does
// and offers the one step that gets it going. No tab requires another.

struct DiscoverView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Find something to print", systemImage: "sparkles")
        } description: {
            Text("Featured models, Forge Originals, and models you save from a link. Coming in Phase 1.")
        }
        .safeAreaInset(edge: .top) {
            GuideTipView("tour.start").padding(.horizontal, Tokens.Spacing.l)
        }
    }
}

struct SearchView: View {
    @State private var query = ""
    var body: some View {
        ContentUnavailableView.search(text: query)
            .searchable(text: $query, prompt: "Models and projects")
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appGuides) private var guides
    @Environment(\.aiServices) private var ai
    @State private var showingWelcome = false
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
                        Text("On device by default: Apple's model or Forge's own. Your own Claude account is opt-in.")
                    }
                }
                if let guides {
                    @Bindable var guides = guides
                    Section {
                        Toggle("Show tips", isOn: $guides.showsTips)
                        NavigationLink("Help pages") { HelpLibraryView(Array(guides.content.helpPages.values)) }
                        if guides.walkthrough(ForgeGuides.welcomeID) != nil {
                            Button("Welcome to Forge", systemImage: "hand.wave") { showingWelcome = true }
                        }
                    } header: {
                        Text("Help")
                    } footer: {
                        Text("Tips appear once, when they're useful. What they react to stays on this device.")
                    }
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
                    Link("Source code (AGPL-3.0)", destination: URL(string: "https://github.com/h3ckman/forge-ios")!)
                    NavigationLink("Licenses") { LicensesView() }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .fullScreenCover(isPresented: $showingWelcome) {
                if let welcome = guides?.walkthrough(ForgeGuides.welcomeID) {
                    WalkthroughSheet(welcome, detents: [.large])
                }
            }
        }
    }
}
