// SPDX-License-Identifier: AGPL-3.0-only
import ForgeAI
import ForgeUI
import SwiftUI

/// Settings › AI (forge D-51): which model, inline with its footer, as Maps' Preferences
/// lists a single choice; Thingforge's own model and its download; and Advanced, for the
/// person's Claude key. Says plainly where requests go.
struct SettingsAIView: View {
    @Bindable var ai: AIServices
    @State private var error: String?
    @State private var confirmDelete = false

    /// Automatic, the two on-device models and no AI up front; the person's own key is advanced (D-51).
    private var choices: [AIProviderChoice] { [.automatic, .appleOnDevice, .forgeOnDevice, .off] }

    var body: some View {
        Form {
            Section {
                Picker("Model", selection: $ai.choice) {
                    ForEach(choices) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .accessibilityIdentifier("ai.model")
                if ai.choice == .automatic {
                    LabeledContent("Using", value: ai.automaticChoice ?? String(localized: "No AI Yet"))
                }
                if let reason = ai.unavailableReason, ai.choice != .claude {
                    Text(reason).font(.footnote).foregroundStyle(.secondary)
                }
            } header: {
                Text("Model")
            } footer: {
                Text("Free and private: on-device models run on this device and nothing is sent anywhere. Automatic uses Thingforge's own model, the same on every device, and Apple's model while Thingforge's isn't downloaded or doesn't fit. AI suggests; you decide. Every value AI chooses is marked AI and names the model.")
            }

            SettingsLocalModelSection(ai: ai, store: ai.localStore, confirmDelete: $confirmDelete, error: $error)

            if ai.choice == .off {
                Section {
                } footer: {
                    Text("AI is off. Every feature works without it.")
                }
            }

            if ai.choice == .appleOnDevice {
                Section("Apple on Device") {
                    LabeledContent("Status", value: ai.onDevice == nil ? String(localized: "Checking…") : (ai.onDevice?.unavailableReason ?? String(localized: "Ready")))
                }
            }

            Section {
                NavigationLink("Advanced", value: SettingsRoute.aiAdvanced)
                    .accessibilityIdentifier("ai.advanced")
            } footer: {
                Text("Use your own Claude account with an API key.")
            }
            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(Tokens.Color.Status.critical))
                }
            }
        }
        .navigationTitle("AI")
        .navigationBarTitleDisplayMode(.inline)
        .task { await ai.refresh() }
    }
}
