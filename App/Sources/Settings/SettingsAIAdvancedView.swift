// SPDX-License-Identifier: AGPL-3.0-only
import ForgeAI
import ForgeUI
import SwiftUI

/// Settings › AI › Advanced: Claude with the person's own API key, kept in the Keychain, and
/// where its requests go.
struct SettingsAIAdvancedView: View {
    @Bindable var ai: AIServices
    @State private var key = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Toggle("Use Claude with Your API Key", isOn: $ai.usesClaude)
                    .accessibilityIdentifier("ai.claude")
                if ai.hasClaudeKey {
                    LabeledContent("API Key", value: String(localized: "Saved in the Keychain"))
                    Button("Remove Key", role: .destructive) { run { try ai.removeClaudeKey() } }
                        .accessibilityIdentifier("ai.claude.remove-key")
                } else {
                    SecureField("Anthropic API Key", text: $key)
                        .textContentType(.password)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier("ai.claude.key")
                    Button("Save Key") { run { try ai.saveClaudeKey(key); key = "" } }
                        .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityIdentifier("ai.claude.save-key")
                }
                LabeledContent("Model", value: ai.claude.model)
            } header: {
                Text("Claude")
            } footer: {
                Text("Requests leave this device: they go straight to Anthropic with your key and are billed to your Anthropic account. Thingforge never sees the key or what you send, and the key stays in this device's Keychain. Anthropic's terms and privacy policy apply. Create a key in the Claude Console.")
            }
            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color(Tokens.Color.Status.critical))
                }
            }
        }
        .navigationTitle("Advanced")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
            error = nil
        } catch {
            self.error = String(localized: "Couldn't update the Keychain: \(String(describing: error))")
        }
    }
}
