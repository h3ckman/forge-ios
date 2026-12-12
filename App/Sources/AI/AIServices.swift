// SPDX-License-Identifier: AGPL-3.0-only
import ForgeAI
import ForgeAIApple
import ForgeLocalModel
import Foundation
import Observation
import ProjectFormat
import SwiftUI

/// The model the person chose in Settings › AI (forge D-51).
enum AIProviderChoice: String, CaseIterable, Identifiable {
    /// Forge's own model where it's downloaded and the device fits it (the same answers on
    /// every platform), else Apple's model, else no AI (forge D-51).
    case automatic
    /// Apple's on-device model (the raw value predates `automatic`).
    case appleOnDevice = "onDevice"
    /// Forge's own on-device model, downloaded on demand.
    case forgeOnDevice
    /// The person's own Claude account through their API key; requests go to Anthropic.
    case claude
    /// No AI: every feature works without it (D-36).
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: String(localized: "Automatic")
        case .appleOnDevice: String(localized: "Apple on device")
        case .forgeOnDevice: String(localized: "Thingforge on-device model")
        case .claude: String(localized: "Claude, with your API key")
        case .off: String(localized: "No AI")
        }
    }
}

/// What each on-device provider handles, from the eval reports (forge D-51: a feature ships
/// on a provider only if it passes that feature's evals). `docs/reports/ai/` has the runs.
enum AIFeatureSupport {
    enum Status { case passes, fails, unmeasured }

    static func status(_ feature: String, on provider: String) -> Status {
        switch (feature, provider) {
        case (FillTemplateFeature.id, LlamaProvider.providerID): .passes
        case (CSGProgramFeature.id, LlamaProvider.providerID): .fails
        case (CSGProgramFeature.id, OnDeviceProvider.providerID): .fails
        // Apple's model is the platform default the instruction sets were written for; until
        // its run is recorded it's trusted for the small features.
        default: .unmeasured
        }
    }
}

extension Notification.Name {
    /// Posted by the workspace around a slice: the on-device model unloads for it.
    static let forgeSlicingWillStart = Notification.Name("forge.slicing.willStart")
    static let forgeSlicingDidEnd = Notification.Name("forge.slicing.didEnd")
}

/// Which AI the app can use now, and the features it runs (forge D-51). Views read it from
/// the environment and ask for a feature's provider, never for a concrete provider.
@MainActor @Observable
final class AIServices {
    var choice: AIProviderChoice {
        didSet { defaults.set(choice.rawValue, forKey: Self.choiceKey) }
    }
    private(set) var hasClaudeKey = false
    /// Apple's on-device model's state; `nil` until checked.
    private(set) var onDevice: AICapabilities?
    /// Forge's own model's state; `nil` until checked.
    private(set) var forgeModel: AICapabilities?
    /// `create.fill-template`; `nil` only if the shipped content failed to load.
    let fillTemplate: FillTemplateFeature?
    /// Forge's model file: download, progress, delete.
    let localStore: LocalModelStore
    @ObservationIgnored let local: LlamaProvider

    @ObservationIgnored private let keys: any APIKeyStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let onDeviceProvider: any AIProvider
    @ObservationIgnored private let http: any HTTPClient
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    private static let choiceKey = "ai.provider"

    init(keys: any APIKeyStore = KeychainKeyStore(), defaults: UserDefaults = .standard,
         onDevice: any AIProvider = OnDeviceProvider(), http: any HTTPClient = URLSessionHTTPClient(),
         localStore: LocalModelStore? = nil, localHost: LocalModelHost? = nil) {
        self.keys = keys
        self.defaults = defaults
        onDeviceProvider = onDevice
        self.http = http
        let store = localStore ?? LocalModelStore(defaults: defaults)
        self.localStore = store
        local = LlamaProvider(host: localHost ?? LocalModelHost(model: store.model, locate: { await store.locate() }))
        choice = defaults.string(forKey: Self.choiceKey).flatMap(AIProviderChoice.init(rawValue:)) ?? .automatic
        fillTemplate = try? FillTemplateFeature.bundled()
        hasClaudeKey = Self.readKeyPresence(keys)
        watchSlicing()
    }

    var claude: AnthropicProvider { AnthropicProvider(keys: keys, http: http) }

    /// The provider `feature` uses now; `nil` when none is ready.
    func provider(for feature: String) -> (any AIProvider)? {
        let apple = onDevice?.isAvailable == true ? onDeviceProvider : nil
        // Read from the store, so a download that finishes makes the model the answer at once.
        let forgeFits = LocalModelHost.platformReason == nil && MemoryBudget().verdict(for: localStore.model) != .deviceTooSmall
        let forge = localStore.state == .ready && forgeFits ? local : nil
        switch choice {
        case .automatic:
            let candidates: [(any AIProvider)?] = [forge, apple]
            let usable = candidates.compactMap { $0 }.filter { AIFeatureSupport.status(feature, on: $0.label.id) != .fails }
            return usable.first
        case .appleOnDevice: return apple
        case .forgeOnDevice: return forge
        case .claude: return hasClaudeKey ? claude : nil
        case .off: return nil
        }
    }

    /// The provider Create's template suggestions use.
    var provider: (any AIProvider)? { provider(for: FillTemplateFeature.id) }

    /// What caps Create's AI control (forge D-45): Help on device, Lead with Claude. On
    /// device includes a Forge model that can still be downloaded: the first AI use offers it.
    var tier: AITier {
        if choice == .claude { return provider != nil ? .cloud : .none }
        return provider != nil || localModelOffer != nil ? .onDevice : .none
    }

    /// Whether Forge's own model can run on this device, downloaded or not.
    var forgeModelFits: Bool {
        LocalModelHost.platformReason == nil && MemoryBudget().verdict(for: localStore.model) != .deviceTooSmall
    }

    /// The size of Forge's model's download, as Files would show it.
    var forgeModelDownloadSize: String {
        ByteCountFormatter.string(fromByteCount: localStore.model.byteCount, countStyle: .file)
    }

    /// What to tell someone who asks for AI while Forge's model isn't here yet: offer the
    /// download (with its size) at first use, never at launch (forge D-51). `nil` when the
    /// model is ready, can't run on this device, or another model was chosen.
    var localModelOffer: LocalModelOffer? {
        guard choice == .automatic || choice == .forgeOnDevice, LocalModelHost.platformReason == nil,
              MemoryBudget().verdict(for: localStore.model) != .deviceTooSmall else { return nil }
        switch localStore.state {
        case .ready: return nil
        case .notDownloaded, .failed: return .download(size: ByteCountFormatter.string(fromByteCount: localStore.model.byteCount, countStyle: .file))
        case .waiting(let reason): return .waiting(reason)
        case .downloading(let fraction): return .downloading(fraction)
        case .verifying: return .downloading(1)
        }
    }

    /// Whether the person already said no to the download offer; Settings › AI still has it.
    var declinedLocalModel: Bool {
        get { defaults.bool(forKey: Self.declinedKey) }
        set { defaults.set(newValue, forKey: Self.declinedKey) }
    }
    private static let declinedKey = "ai.localModel.declined"

    /// Who answers under Automatic now, for Settings.
    var automaticChoice: String? { provider(for: FillTemplateFeature.id)?.label.name }

    /// Why the chosen provider isn't ready, to show in Settings.
    var unavailableReason: String? {
        switch choice {
        case .automatic:
            provider == nil
                ? String(localized: "No on-device model is ready. Download Thingforge's model below, or turn on Apple Intelligence. Everything else works without AI.")
                : nil
        case .appleOnDevice: onDevice.map { $0.isAvailable ? nil : $0.unavailableReason } ?? nil
        case .forgeOnDevice: forgeModel.map { $0.isAvailable ? nil : $0.unavailableReason } ?? nil
        case .claude: hasClaudeKey ? nil : String(localized: "Add your Anthropic API key")
        case .off: nil
        }
    }

    func refresh() async {
        onDevice = await onDeviceProvider.capabilities()
        await localStore.refresh()
        forgeModel = await local.capabilities()
        hasClaudeKey = Self.readKeyPresence(keys)
    }

    /// Deletes Forge's model from this device, unloading it first.
    func deleteLocalModel() async throws {
        await local.host.unload()
        try await localStore.delete()
        forgeModel = await local.capabilities()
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

    private func watchSlicing() {
        let host = local.host
        observers.append(NotificationCenter.default.addObserver(forName: .forgeSlicingWillStart, object: nil, queue: nil) { _ in
            Task { await host.pause("slicing") }
        })
        observers.append(NotificationCenter.default.addObserver(forName: .forgeSlicingDidEnd, object: nil, queue: nil) { _ in
            Task { await host.resume("slicing") }
        })
    }

    private static func readKeyPresence(_ keys: any APIKeyStore) -> Bool {
        ((try? keys.key(for: AnthropicProvider.providerID)) ?? nil)?.isEmpty == false
    }
}

enum LocalModelOffer: Equatable {
    case download(size: String)
    case downloading(Double)
    case waiting(String)
}

extension EnvironmentValues {
    @Entry var aiServices: AIServices?
}

/// Settings › AI: which model, its state, Forge's model download, and the Claude key. Says
/// plainly where requests go.
struct AISettingsView: View {
    @Bindable var ai: AIServices
    @State private var key = ""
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
                if ai.choice == .automatic {
                    LabeledContent("Using", value: ai.automaticChoice ?? String(localized: "No AI yet"))
                }
                if let reason = ai.unavailableReason, ai.choice != .claude {
                    Text(reason).font(.footnote).foregroundStyle(.secondary)
                }
            } header: {
                Text("Model")
            } footer: {
                Text("Free and private: on-device models run on this device and nothing is sent anywhere. Automatic uses Thingforge's own model, the same on every device, and Apple's model while Thingforge's isn't downloaded or doesn't fit. AI suggests; you decide. Every value AI chooses is marked AI and names the model.")
            }

            LocalModelSection(ai: ai, store: ai.localStore, confirmDelete: $confirmDelete, error: $error)

            if ai.choice == .off {
                Section {
                } footer: {
                    Text("AI is off. Every feature works without it.")
                }
            }

            if ai.choice == .appleOnDevice {
                Section("Apple on device") {
                    LabeledContent("Status", value: ai.onDevice == nil ? String(localized: "Checking…") : (ai.onDevice?.unavailableReason ?? String(localized: "Ready")))
                }
            }

            Section {
                NavigationLink("Advanced") { advanced }
            } footer: {
                Text("Use your own Claude account with an API key.")
            }
            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("AI")
        .task { await ai.refresh() }
    }

    private var advanced: some View {
        Form {
            Section {
                Toggle("Use Claude with your API key", isOn: Binding(get: { ai.choice == .claude }, set: { ai.choice = $0 ? .claude : .automatic }))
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
                Text("Requests leave this device: they go straight to Anthropic with your key and are billed to your Anthropic account. Thingforge never sees the key or what you send, and the key stays in this device's Keychain. Anthropic's terms and privacy policy apply. Create a key in the Claude Console.")
            }
        }
        .navigationTitle("Advanced")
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

/// "Forge on-device model": size, download with progress, delete, and why it can't run here.
private struct LocalModelSection: View {
    let ai: AIServices
    @Bindable var store: LocalModelStore
    @Binding var confirmDelete: Bool
    @Binding var error: String?

    private var size: String { ByteCountFormatter.string(fromByteCount: store.model.byteCount, countStyle: .file) }

    var body: some View {
        Section {
            LabeledContent("Model", value: store.model.name)
            LabeledContent("Size", value: size)
            switch store.state {
            case .notDownloaded:
                if deviceTooSmall {
                    Text("This device doesn't have enough memory for Thingforge's on-device model.").foregroundStyle(.secondary)
                } else {
                    Button("Download (\(size))", systemImage: "arrow.down.circle") { store.download() }
                }
            case .waiting(let reason):
                Text(reason).foregroundStyle(.secondary)
                Button("Download now") { store.download(anyway: true) }
            case .downloading(let fraction):
                ProgressView(value: fraction) { Text("Downloading…") } currentValueLabel: { Text(fraction.formatted(.percent.precision(.fractionLength(0)))) }
                Button("Stop", role: .cancel) { store.cancel() }
            case .verifying:
                ProgressView { Text("Checking the download…") }
            case .ready:
                LabeledContent("Status", value: ai.forgeModel?.unavailableReason ?? String(localized: "Ready"))
                Button("Delete from this device", role: .destructive) { confirmDelete = true }
            case .failed(let message):
                Text(message).foregroundStyle(.red)
                Button("Try again") { store.download() }
            }
            Toggle("Download over cellular", isOn: $store.allowsCellular)
        } header: {
            Text("Thingforge on-device model")
        } footer: {
            Text("\(store.model.name) by \(store.model.author), \(store.model.licence). It runs on this device with nothing sent anywhere, for devices without Apple Intelligence. Downloaded from Thingforge's own release, checked, and kept out of backups.")
        }
        .onChange(of: store.state) { _, state in
            if state == .ready { Task { await ai.refresh() } }
        }
        .confirmationDialog("Delete Thingforge's on-device model?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete (\(size))", role: .destructive) {
                Task {
                    do { try await ai.deleteLocalModel() } catch { self.error = error.localizedDescription }
                }
            }
        } message: {
            Text("AI that needs it stops working until you download it again.")
        }
    }

    private var deviceTooSmall: Bool { MemoryBudget().verdict(for: store.model) == .deviceTooSmall }
}

extension View {
    /// The download offer at first AI use: the model's name and size, what it does, and
    /// whether AI can answer meanwhile (Apple's model) or not until it's here.
    func localModelPrompt(_ offer: Binding<LocalModelOffer?>, ai: AIServices?, onContinue: @escaping () -> Void) -> some View {
        modifier(LocalModelPrompt(offer: offer, ai: ai, onContinue: onContinue))
    }
}

private struct LocalModelPrompt: ViewModifier {
    @Binding var offer: LocalModelOffer?
    let ai: AIServices?
    let onContinue: () -> Void

    private var isPresented: Binding<Bool> {
        Binding(get: { offer != nil }, set: { if !$0 { offer = nil } })
    }

    private var canAnswerNow: Bool { ai?.provider != nil }

    func body(content: Content) -> some View {
        content.alert(title, isPresented: isPresented, presenting: offer) { offer in
            switch offer {
            case .download(let size):
                Button("Download (\(size))") {
                    ai?.localStore.download()
                    if canAnswerNow { onContinue() }
                }
                Button(canAnswerNow ? String(localized: "Not now, use Apple's model") : String(localized: "Not now"), role: .cancel) {
                    ai?.declinedLocalModel = true
                    if canAnswerNow { onContinue() }
                }
            case .downloading, .waiting:
                if canAnswerNow { Button("Use Apple's model meanwhile") { onContinue() } }
                Button("OK", role: .cancel) {}
            }
        } message: { offer in
            switch offer {
            case .download:
                Text("\(ai?.localStore.model.name ?? "") runs on this device and nothing is sent anywhere. Download it once to use AI here; everything else works without it.")
            case .downloading(let fraction):
                Text("Thingforge's on-device model is downloading (\(fraction.formatted(.percent.precision(.fractionLength(0))))). AI suggestions use it once it's here.")
            case .waiting(let reason):
                Text(reason)
            }
        }
    }

    private var title: String {
        switch offer {
        case .download, nil: String(localized: "Download Thingforge's on-device model?")
        case .downloading, .waiting: String(localized: "Thingforge's model isn't ready yet")
        }
    }
}
