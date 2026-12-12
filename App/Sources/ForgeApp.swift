// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ModelViewer
import ModelViewerWGPU

@main
struct ForgeApp: App {
    @State private var guides: AppGuides
    @State private var ai: AIServices

    init() {
        AppGuides.configureTips()
        // Made here and handed to State, not read back from it: State makes an Observable
        // object lazily, so reading it before SwiftUI installs it makes a second one, and the
        // welcome's actions and screens would go to an object nobody shows.
        let guides = AppGuides(content: .bundled())
        let ai = AIServices()
        ForgeGuides.install(on: guides, ai: ai)
        _guides = State(initialValue: guides)
        _ai = State(initialValue: ai)
        PrintNotifier.shared.install()
    }

    var body: some Scene {
        WindowGroup {
            // The test host shows no welcome: tests render their own windows over it.
            RootView(showsWelcome: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil)
                .measuresWorkspaceLayout()
                .environment(\.appGuides, guides)
                .environment(\.aiServices, ai)
                .environment(\.wgpuPlateView, WGPUPlate.view)
                .environment(AppServices.shared.printer)
                .task { await ai.refresh() }
                .task { ProjectIndex.updateSpotlight() }
                .onOpenURL { AppRouter.shared.open($0) }
                .forgeTipStyle()
        }
        .commands { WorkspaceCommands() }
    }
}
