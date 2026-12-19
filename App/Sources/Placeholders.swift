// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TipsSetting.key) private var showsTips = true
    @State private var tipsReset = false
    @Environment(\.aiServices) private var ai
    @State private var showingWelcome = false
    @Environment(DemoMode.self) private var demo
    @Environment(ProblemReports.self) private var problems
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false
    var body: some View {
        @Bindable var demo = demo
        NavigationStack {
            Form {
                Section("Printer") {
                    NavigationLink("Printers") {
                        if rebuilt { PrintersView(library: PrinterLibrary.shared) } else { PrinterListView() }
                    }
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
                    Toggle("Show tips", isOn: $showsTips)
                        .onChange(of: showsTips) { _, on in TipsSetting.isOn = on }
                    Button("Reset tips") {
                        Task {
                            await TipsSetting.resetAll()
                            tipsReset = true
                        }
                    }
                    .disabled(!showsTips)
                    NavigationLink("Help pages") { HelpLibraryView() }
                    // A plain row like the rest of the section, without an icon none of them has.
                    Button("Welcome to Thingforge") { showingWelcome = true }
                    NavigationLink { ProblemReportsView() } label: {
                        LabeledContent("Problem reports") {
                            if problems.unseenCount > 0 { Text(problems.unseenCount.formatted()) }
                        }
                    }
                } header: {
                    Text("Help")
                } footer: {
                    Text("Tips appear once, when they're useful. What they react to stays on this device.")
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
            .welcomeSheet(isPresented: $showingWelcome, isRevisit: true)
            .alert("Tips reset", isPresented: $tipsReset) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Tips appear again when they're useful.")
            }
        }
    }
}
