// SPDX-License-Identifier: AGPL-3.0-only
import ForgeAI
import ForgeAIApple
import Foundation
import Observation
import ProjectFormat
import SwiftUI

/// The model the person chose in Settings › AI (forge D-51).
enum AIProviderChoice: String, CaseIterable, Identifiable {
    /// Apple's on-device model: the default, free, nothing leaves the device (D-24).
    case onDevice
    /// The person's own Claude account through their API key; requests go to Anthropic.
    case claude
    /// No AI: every feature works without it (D-36).
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onDevice: String(localized: "Apple on device")
        case .claude: String(localized: "Claude, with your API key")
        case .off: String(localized: "No AI")
        }
    }
}

/// Which AI the app can use now, and the features it runs (forge D-51). Views read it from
/// the environment and ask for `provider`, never for a concrete provider.
@MainActor @Observable
final class AIServices {
    var choice: AIProviderChoice {
        didSet { defaults.set(choice.rawValue, forKey: Self.choiceKey) }
    }
    private(set) var hasClaudeKey = false
    /// The on-device model's state; `nil` until checked.
    private(set) var onDevice: AICapabilities?
    /// `create.fill-template`; `nil` only if the shipped content failed to load.
    let fillTemplate: FillTemplateFeature?

    @ObservationIgnored private let keys: any APIKeyStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let onDeviceProvider: any AIProvider
    @ObservationIgnored private let http: any HTTPClient
    private static let choiceKey = "ai.provider"

    init(keys: any APIKeyStore = KeychainKeyStore(), defaults: UserDefaults = .standard,
         onDevice: any AIProvider = OnDeviceProvider(), http: any HTTPClient = URLSessionHTTPClient()) {
        self.keys = keys
        self.defaults = defaults
        onDeviceProvider = onDevice
        self.http = http
        choice = defaults.string(forKey: Self.choiceKey).flatMap(AIProviderChoice.init(rawValue:)) ?? .onDevice
        fillTemplate = try? FillTemplateFeature.bundled()
        hasClaudeKey = Self.readKeyPresence(keys)
    }

    var claude: AnthropicProvider { AnthropicProvider(keys: keys, http: http) }

    /// The provider features use now; `nil` when the chosen one isn't ready.
    var provider: (any AIProvider)? {
        switch choice {
        case .onDevice: onDevice?.isAvailable == true ? onDeviceProvider : nil
        case .claude: hasClaudeKey ? claude : nil
        case .off: nil
        }
    }

    /// What caps Create's AI control (forge D-45): Help on device, Lead with Claude.
    var tier: AITier {
        guard provider != nil else { return .none }
        return choice == .claude ? .cloud : .onDevice
    }

    /// Why the chosen provider isn't ready, to show in Settings.
    var unavailableReason: String? {
        switch choice {
        case .onDevice: onDevice.map { $0.isAvailable ? nil : $0.unavailableReason } ?? nil
        case .claude: hasClaudeKey ? nil : String(localized: "Add your Anthropic API key")
        case .off: nil
        }
    }

    func refresh() async {
        onDevice = await onDeviceProvider.capabilities()
        hasClaudeKey = Self.readKeyPresence(keys)
    }

    func saveClaudeKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try keys.setKey(trimmed, for: AnthropicProvider.providerID)
        hasClaudeKey = true
    }

    func removeClaudeKey() throws {
        try keys.removeKey(for: AnthropicProvider.providerID)
        hasClaudeKey = false
    }

    private static func readKeyPresence(_ keys: any APIKeyStore) -> Bool {
        ((try? keys.key(for: AnthropicProvider.providerID)) ?? nil)?.isEmpty == false
    }
}

extension EnvironmentValues {
    @Entry var aiServices: AIServices?
}

/// Settings › AI: which model, its state, and the Claude key. Says plainly where requests go.
struct AISettingsView: View {
    @Bindable var ai: AIServices
    @State private var key = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Picker("Model", selection: $ai.choice) {
                    ForEach(AIProviderChoice.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Model")
            } footer: {
                Text("AI suggests; you decide. Every value AI chooses is marked AI and names the model.")
            }

            switch ai.choice {
            case .onDevice:
                Section {
                    LabeledContent("Status", value: ai.onDevice == nil ? String(localized: "Checking…") : (ai.unavailableReason ?? String(localized: "Ready")))
                } footer: {
                    Text("Free and private: Apple's model runs on this device and nothing is sent anywhere.")
                }
            case .claude:
                Section {
                    if ai.hasClaudeKey {
                        LabeledContent("API key", value: String(localized: "Saved in the Keychain"))
                        Button("Remove key", role: .destructive) { run { try ai.removeClaudeKey() } }
                    } else {
                        SecureField("Anthropic API key", text: $key)
                            .textContentType(.password)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Button("Save key") { run { try ai.saveClaudeKey(key); key = "" } }
                            .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    LabeledContent("Model", value: ai.claude.model)
                } header: {
                    Text("Claude")
                } footer: {
                    Text("Requests leave this device: they go straight to Anthropic with your key and are billed to your Anthropic account. Forge never sees the key or what you send, and the key stays in this device's Keychain. Anthropic's terms and privacy policy apply. Create a key in the Claude Console.")
                }
            case .off:
                Section {
                } footer: {
                    Text("AI is off. Every feature works without it.")
                }
            }
            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("AI")
        .task { await ai.refresh() }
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
