// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import PrinterKit

/// How Forge reaches the printer (forge D-39): Klipper through Moonraker, OctoPrint, or no
/// network at all (export to Files, an SD card, or the share sheet). The only place in the
/// app that names connectors.
struct PrinterConnectionForm: View {
    @AppStorage(PrinterSetup.kindKey) private var savedKind = ""
    @AppStorage(PrinterSetup.addressKey) private var savedAddress = ""
    @State private var kind: PrinterSetup.Kind = .moonraker
    @State private var draft = ""
    @State private var apiKey = ""
    @State private var requesting: Task<Void, Never>?
    @State private var message: String?

    private var trimmed: String { draft.trimmingCharacters(in: .whitespaces) }
    private var draftSetup: PrinterSetup { PrinterSetup(kind: kind, address: kind.needsAddress ? trimmed : "") }
    private var canSave: Bool { !kind.needsAddress || (!trimmed.isEmpty && (kind != .octoPrint || !apiKey.isEmpty)) }
    private var hasSaved: Bool { PrinterSetup(kind: savedKind, address: savedAddress) != nil }

    var body: some View {
        Form {
            Section {
                Picker("Connection", selection: $kind) {
                    Text("Klipper (Moonraker)").tag(PrinterSetup.Kind.moonraker)
                    Text("OctoPrint").tag(PrinterSetup.Kind.octoPrint)
                    Text("No network: export").tag(PrinterSetup.Kind.export)
                }
            } footer: {
                Text(kindFooter)
            }

            if kind.needsAddress {
                Section {
                    TextField(kind == .octoPrint ? "octopi.local" : "forge-pi.local", text: $draft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                } header: {
                    Text("Address")
                } footer: {
                    Text("The printer's (or its host's) name or IP address on your network.")
                }
            }

            if kind == .octoPrint {
                Section {
                    SecureField("API key", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if requesting == nil {
                        Button("Request a key from OctoPrint") { requestKey() }
                            .disabled(trimmed.isEmpty)
                    } else {
                        HStack {
                            ProgressView()
                            Text("Approve Forge in OctoPrint's web interface…")
                        }
                        Button("Stop waiting", role: .cancel) { requesting?.cancel(); requesting = nil }
                    }
                } header: {
                    Text("Access")
                } footer: {
                    Text("Forge asks OctoPrint for its own key; you approve it in OctoPrint. The key stays in this device's Keychain.")
                }
            }

            Section {
                Button("Save") { save() }
                    .disabled(!canSave)
                if hasSaved {
                    Button("Forget this printer", role: .destructive) { forget() }
                }
            } footer: {
                if let message { Text(message) }
            }
        }
        .navigationTitle("Printer connection")
        .onAppear(perform: load)
        .onDisappear { requesting?.cancel() }
    }

    private var kindFooter: String {
        switch kind {
        case .moonraker: "Any Klipper printer with Moonraker: stock Klipper printers, or a printer with a Raspberry Pi."
        case .octoPrint: "A printer connected to OctoPrint."
        case .export: "Save G-code to Files or an SD card, or share it, and start it on the printer."
        }
    }

    private func load() {
        guard let saved = PrinterSetup(kind: savedKind, address: savedAddress) else { return }
        kind = saved.kind
        draft = saved.address
        apiKey = PrinterKeychain.apiKey(for: saved) ?? ""
    }

    private func save() {
        let setup = draftSetup
        if setup.kind == .octoPrint {
            guard PrinterKeychain.setAPIKey(apiKey, for: setup) else {
                message = "Couldn't save the key in the Keychain."
                return
            }
        }
        savedKind = setup.kind.rawValue
        savedAddress = setup.address
        message = "Saved."
    }

    private func forget() {
        if let saved = PrinterSetup(kind: savedKind, address: savedAddress) { PrinterKeychain.setAPIKey(nil, for: saved) }
        savedKind = ""
        savedAddress = ""
        draft = ""
        apiKey = ""
        message = nil
    }

    /// OctoPrint's AppKeys flow: the person approves the request in OctoPrint.
    private func requestKey() {
        let address = trimmed
        message = nil
        requesting = Task {
            defer { requesting = nil }
            do {
                let appKeys = OctoPrintAppKeys(endpoint: try PrinterEndpoint(address))
                guard try await appKeys.isAvailable() else {
                    message = "No OctoPrint that hands out keys answered at this address. Check the address, or copy a key from OctoPrint's settings (Application Keys)."
                    return
                }
                apiKey = try await appKeys.authorize(app: "Forge")
                message = "Key received. Save to use it."
            } catch is CancellationError {
            } catch PrinterError.cancelled {
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
