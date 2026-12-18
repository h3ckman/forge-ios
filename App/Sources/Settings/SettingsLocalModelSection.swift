// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import ForgeUI
import SwiftUI

/// Thingforge's on-device model in Settings › AI: its size, the download with its progress,
/// deleting it, and why it can't run here.
struct SettingsLocalModelSection: View {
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
                        .accessibilityIdentifier("ai.local.download")
                }
            case .waiting(let reason):
                Text(reason).foregroundStyle(.secondary)
                Button("Download Now") { store.download(anyway: true) }
            case .downloading(let fraction):
                ProgressView(value: fraction) {
                    Text("Downloading…")
                } currentValueLabel: {
                    Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                }
                Button("Stop", role: .cancel) { store.cancel() }
            case .verifying:
                ProgressView { Text("Checking the Download…") }
            case .ready:
                LabeledContent("Status", value: ai.forgeModel?.unavailableReason ?? String(localized: "Ready"))
                Button("Delete from This Device", role: .destructive) { confirmDelete = true }
                    .accessibilityIdentifier("ai.local.delete")
                    .confirmationDialog("Delete Thingforge's on-device model?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete (\(size))", role: .destructive) {
                            Task {
                                do { try await ai.deleteLocalModel() } catch { self.error = error.localizedDescription }
                            }
                        }
                    } message: {
                        Text("AI that needs it stops working until you download it again.")
                    }
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color(Tokens.Color.Status.critical))
                Button("Try Again") { store.download() }
            }
            Toggle(isOn: $store.allowsCellular) {
                Text("Download over Cellular")
                Text("Otherwise the model waits for Wi-Fi.")
            }
        } header: {
            Text("Thingforge On-Device Model")
        } footer: {
            Text("\(store.model.name) by \(store.model.author), \(store.model.licence). It runs on this device with nothing sent anywhere, for devices without Apple Intelligence. Downloaded from Thingforge's own release, checked, and kept out of backups.")
        }
        .onChange(of: store.state) { _, state in
            if state == .ready { Task { await ai.refresh() } }
        }
    }

    private var deviceTooSmall: Bool { MemoryBudget().verdict(for: store.model) == .deviceTooSmall }
}
