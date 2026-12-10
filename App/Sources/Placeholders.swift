// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// Every tab works on its own (D-36): until it's built or set up, it explains what it does
// and offers the one step that gets it going. No tab requires another.

struct DiscoverView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Find something to print", systemImage: "sparkles")
        } description: {
            Text("Featured models, Forge Originals, and models you save from a link. Coming in Phase 1.")
        }
    }
}

struct CreateView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Make something", systemImage: "plus.square.on.square")
        } description: {
            Text("Import a file, scan an object, or describe a part.")
        }
    }
}

struct ProjectsView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Your projects", systemImage: "folder")
        } description: {
            Text("Pick the folder where your print projects live, in iCloud Drive or on this device.")
        } actions: {
            Button("Choose a folder") {}
                .buttonStyle(.borderedProminent)
                .disabled(true)
        }
    }
}

struct SearchView: View {
    @State private var query = ""
    var body: some View {
        ContentUnavailableView.search(text: query)
            .searchable(text: $query, prompt: "Models and projects")
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Printer") { NavigationLink("Connection") { PrinterConnectionForm() } }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
                    Link("Source code (AGPL-3.0)", destination: URL(string: "https://github.com/h3ckman/forge-ios")!)
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
