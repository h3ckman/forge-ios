// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where the printer is: a host name, IP address, or URL of its Moonraker.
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
