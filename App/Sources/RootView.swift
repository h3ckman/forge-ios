// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The top level (forge-ios docs/app-structure.md, D-33): Discover · Create · Projects · Printer,
/// plus Search. A tab bar when compact, a sidebar otherwise. Settings opens from a toolbar button.
struct RootView: View {
    enum Section: Hashable { case discover, create, projects, printer, search }
    @State private var selection: Section = .discover
    @State private var showingSettings = false
    @State private var workspace: WorkspaceSession?

    var body: some View {
        TabView(selection: $selection) {
            Tab("Discover", systemImage: "sparkles", value: .discover) {
                TabRoot(title: "Discover", showingSettings: $showingSettings) { DiscoverView() }
            }
            Tab("Create", systemImage: "plus.square.on.square", value: .create) {
                TabRoot(title: "Create", showingSettings: $showingSettings) { CreateView() }
            }
            Tab("Projects", systemImage: "folder", value: .projects) {
                TabRoot(title: "Projects", showingSettings: $showingSettings) { ProjectsView() }
            }
            Tab("Printer", systemImage: "printer", value: .printer) {
                TabRoot(title: "Printer", showingSettings: $showingSettings) { PrinterView() }
            }
            Tab(value: .search, role: .search) {
                TabRoot(title: "Search", showingSettings: $showingSettings) { SearchView() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .fullScreenCover(item: $workspace) { session in
            WorkspaceView(model: session.model)
        }
        .environment(\.openWorkspace, OpenWorkspaceAction { workspace = $0 })
    }
}

/// Each tab's root: its own navigation stack and the Settings button.
private struct TabRoot<Content: View>: View {
    let title: String
    @Binding var showingSettings: Bool
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") { showingSettings = true }
                    }
                }
        }
    }
}
