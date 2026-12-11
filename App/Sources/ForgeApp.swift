// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

@main
struct ForgeApp: App {
    @State private var guides = AppGuides(content: .bundled())
    @State private var ai = AIServices()

    init() {
        AppGuides.configureTips()
        ForgeGuides.install(on: guides, ai: ai)
    }

    var body: some Scene {
        WindowGroup {
            // The test host shows no welcome: tests render their own windows over it.
            RootView(showsWelcome: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil)
                .measuresWorkspaceLayout()
                .environment(\.appGuides, guides)
                .environment(\.aiServices, ai)
                .task { await ai.refresh() }
                .forgeTipStyle()
        }
        .commands { WorkspaceCommands() }
    }
}
