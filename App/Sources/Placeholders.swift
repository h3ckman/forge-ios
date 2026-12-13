// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appGuides) private var guides
    @Environment(\.aiServices) private var ai
    @State private var showingWelcome = false
    @State private var demo = DemoMode.shared
    @State private var problems = ProblemReports.shared
    var body: some View {
        NavigationStack {
            Form {
                Section("Printer") {
                    NavigationLink("Printers") { PrinterListView() }
                    NavigationLink("Notifications") { NotificationSettingsView() }
                }
                DiscoverSettingsSection()
                if let ai {
                    Section {
                        NavigationLink { AISettingsView(ai: ai) } label: {
                            LabeledContent("AI", value: ai.choice.title)
                        }
                    } footer: {
                        Text("On device by default: Apple's model or Thingforge's own. Your own Claude account is opt-in.")
                    }
                }
                Section {
                    if let guides {
                        @Bindable var guides = guides
                        Toggle("Show tips", isOn: $guides.showsTips)
                        NavigationLink("Help pages") { HelpLibraryView(Array(guides.content.helpPages.values)) }
                        if guides.walkthrough(ForgeGuides.welcomeID) != nil {
                            // A plain row like the rest of the section, without an icon none of them has.
                            Button("Welcome to Thingforge") { showingWelcome = true }
                        }
                    }
                    NavigationLink { ProblemReportsView() } label: {
                        LabeledContent("Problem reports") {
                            if problems.unseenCount > 0 { Text(problems.unseenCount.formatted()) }
                        }
                    }
                } header: {
                    Text("Help")
                } footer: {
                    if guides != nil {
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
