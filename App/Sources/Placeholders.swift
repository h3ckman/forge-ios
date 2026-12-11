// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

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
    @Environment(\.openWorkspace) private var openWorkspace

    var body: some View {
        List {
            Section {
                Button {
                    openWorkspace.empty(title: String(localized: "New plate"), importing: true)
                } label: {
                    Label { Text("Import a model") ; Text("STL, 3MF, or OBJ from Files") } icon: { Image(systemName: "square.and.arrow.down") }
                }
                Button {
                    openWorkspace.empty(title: String(localized: "New plate"), testCube: true)
                } label: {
                    Label { Text("Start with a test cube") ; Text("Try the plate without a file") } icon: { Image(systemName: "cube") }
                }
            } footer: {
                Text("Scanning and describing a part come later.")
            }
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
    @Environment(\.guidance) private var guidance
    var body: some View {
        NavigationStack {
            Form {
                Section("Printer") { NavigationLink("Printers") { PrinterListView() } }
                if let guidance {
                    @Bindable var guidance = guidance
                    Section {
                        Toggle("Show tips", isOn: $guidance.showsTips)
                        NavigationLink("Help") { HelpLibraryView(Array(guidance.content.helpPages.values)) }
                    } footer: {
                        Text("Tips appear once, when they're useful. What they react to stays on this device.")
                    }
                }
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
