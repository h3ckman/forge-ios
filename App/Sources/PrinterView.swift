// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The Printer tab. Until a printer is connected it offers "Connect a printer" (D-36);
/// live status comes from PrinterKit (h3ckman/forge-ios#3).
struct PrinterView: View {
    @AppStorage("printer.url") private var printerURL = ""

    var body: some View {
        if printerURL.isEmpty {
            ContentUnavailableView {
                Label("Connect a printer", systemImage: "printer")
            } description: {
                Text("Any Klipper printer with Moonraker, for example forge-pi.local.")
            } actions: {
                NavigationLink("Connect") { PrinterConnectionForm() }
                    .buttonStyle(.borderedProminent)
            }
        } else {
            List {
                Section("Printer") { LabeledContent("Address", value: printerURL) }
                Section { Text("Live status arrives with PrinterKit.").foregroundStyle(.secondary) }
            }
        }
    }
}

struct PrinterConnectionForm: View {
    @AppStorage("printer.url") private var printerURL = ""
    @State private var draft = ""

    var body: some View {
        Form {
            Section {
                TextField("forge-pi.local", text: $draft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            } header: {
                Text("Moonraker address")
            } footer: {
                Text("The host name or IP address of the printer's Raspberry Pi.")
            }
            Section {
                Button("Save") { printerURL = draft.trimmingCharacters(in: .whitespaces) }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                if !printerURL.isEmpty {
                    Button("Forget this printer", role: .destructive) { printerURL = ""; draft = "" }
                }
            }
        }
        .navigationTitle("Printer connection")
        .onAppear { draft = printerURL }
    }
}
