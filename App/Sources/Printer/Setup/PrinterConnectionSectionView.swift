// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// How Thingforge reaches the printer, as form sections: the connector (a menu for a new printer,
/// read-only once saved), the address, and OctoPrint's key with its request through OctoPrint's
/// AppKeys, which the person approves in OctoPrint.
struct PrinterConnectionSectionView: View {
    @Binding var draft: PrinterDraft
    @State private var requesting: Task<Void, Never>?
    @State private var keyMessage: String?

    var body: some View {
        Section {
            if draft.isNew {
                Picker("Connector", selection: $draft.connector) {
                    ForEach(PrinterConnectors.offered, id: \.self) { connector in
                        Text(PrinterConnectors.title(connector)).tag(connector)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("printer-setup.connector")
            } else {
                LabeledContent("Connector", value: PrinterConnectors.title(draft.connector))
            }
            PrinterFieldRowView(title: Text("Address")) {
                TextField("Address", text: $draft.address, prompt: Text(PrinterConnectors.placeholder(draft.connector)))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .accessibilityIdentifier("printer-setup.address")
            }
        } header: {
            Text("Connection")
        } footer: {
            let address = String(localized: "The printer's (or its host's) name or IP address on your network.")
            let connector = PrinterConnectors.footer(draft.connector)
            Text(connector.isEmpty ? address : "\(connector) \(address)")
        }

        if PrinterConnectors.needsAPIKey(draft.connector) {
            Section {
                PrinterFieldRowView(title: Text("API Key")) {
                    SecureField("API Key", text: $draft.apiKey, prompt: Text("Required"))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("printer-setup.api-key")
                }
                if requesting == nil {
                    Button("Request a Key from OctoPrint", action: requestKey)
                        .disabled(draft.address.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityIdentifier("printer-setup.request-key")
                } else {
                    Label {
                        Text("Approve Thingforge in OctoPrint's web interface…")
                    } icon: {
                        ProgressView()
                    }
                    Button("Stop Waiting", role: .cancel) {
                        requesting?.cancel()
                        requesting = nil
                    }
                }
            } header: {
                Text("Access")
            } footer: {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    if let keyMessage { Text(keyMessage) }
                    Text("Thingforge asks OctoPrint for its own key; you approve it in OctoPrint. The key stays in this device's Keychain.")
                }
            }
            .onDisappear { requesting?.cancel() }
        }
    }

    /// OctoPrint's AppKeys flow: the person approves the request in OctoPrint.
    private func requestKey() {
        let address = draft.address.trimmingCharacters(in: .whitespaces)
        keyMessage = nil
        requesting = Task {
            defer { requesting = nil }
            do {
                let appKeys = OctoPrintAppKeys(endpoint: try PrinterEndpoint(address))
                guard try await appKeys.isAvailable() else {
                    keyMessage = String(localized: "No OctoPrint that hands out keys answered at this address. Check the address, or copy a key from OctoPrint's settings (Application Keys).")
                    return
                }
                draft.apiKey = try await appKeys.authorize(app: "Thingforge")
                keyMessage = String(localized: "Key received. Save to use it.")
            } catch is CancellationError {
            } catch PrinterError.cancelled {
            } catch {
                keyMessage = error.localizedDescription
            }
        }
    }
}
