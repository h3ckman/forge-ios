// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import CaptureKit
import Diagnostics
import ForgeUI
import ModelViewer
import ModelViewerWGPU

@main
struct ForgeApp: App {
    @State private var guides: AppGuides
    @State private var ai: AIServices

    init() {
        // First, so a crash later in launch is still reported; it only registers with MetricKit.
        ProblemReports.shared.start()
        let setup = Signposts.begin("launch.setup", .launch)
        defer { setup.end() }
        AppGuides.configureTips()
        // Camera Control's lens picker, drawn by the system over the camera (CaptureKit holds no words).
        CameraControlWords.lens = String(localized: "Lens", comment: "Camera Control: the lens picker's title")
        CameraControlWords.macro = String(localized: "Macro", comment: "Camera Control: the ultra-wide close up, in the lens picker")
        // Made here and handed to State, not read back from it: State makes an Observable
        // object lazily, so reading it before SwiftUI installs it makes a second one, and the
        // guides' actions would go to an object nobody shows.
        let guides = AppGuides(content: .bundled())
        // UI tests and the store screenshots show the app as people see it after the tips.
        if DemoMode.shared.fromLaunchArgument { guides.showsTips = false }
        let ai = AIServices()
        ForgeGuides.install(on: guides)
        _guides = State(initialValue: guides)
        _ai = State(initialValue: ai)
        PrintNotifier.shared.install()
        DemoMode.shared.apply()
        PlateRenderer.removeOldChoice()
    }

    var body: some Scene {
        WindowGroup {
            // The test host shows no welcome: tests render their own windows over it. Nor do
            // UI tests, which start in demo mode from the launch argument.
            RootView(showsWelcome: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
                     && !DemoMode.shared.fromLaunchArgument)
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
