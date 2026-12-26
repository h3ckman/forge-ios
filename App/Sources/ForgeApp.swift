// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit
import CaptureKit
import Diagnostics
import ForgeUI
import ModelViewer
import ModelViewerWGPU

@main
struct ForgeApp: App {
    @State private var ai: AIServices
    /// The stores, gathered once, at the end of launch's setup, and handed to `RootView`.
    private let stores: AppStores

    init() {
        // First, so a crash later in launch is still reported; it only registers with MetricKit.
        ProblemReports.shared.start()
        // Before anything draws in 3D: the renderer takes its memory limit only until its first use.
        RendererMemoryLimit.applyAtLaunch()
        let setup = Signposts.begin("launch.setup", .launch)
        defer { setup.end() }
        // In the test host, tips start from nothing and stay off, so a snapshot shows a tip only
        // when its test asks for it (`Tips.showTipsForTesting`).
        let testing = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if testing { try? Tips.resetDatastore() }
        TipsSetting.configure()
        if testing { TipsSetting.showsTips = false }
        // UI tests and the store screenshots show the app as people see it after the tips.
        if DemoMode.shared.fromLaunchArgument { TipsSetting.isOn = false }
        Welcome.seen = Welcome.hasBeenSeen
        // Camera Control's lens picker, drawn by the system over the camera (CaptureKit holds no words).
        CameraControlWords.lens = String(localized: "Lens", comment: "Camera Control: the lens picker's title")
        CameraControlWords.macro = String(localized: "Macro", comment: "Camera Control: the ultra-wide close up, in the lens picker")
        let ai = AIServices()
        _ai = State(initialValue: ai)
        PrintNotifier.shared.install()
        DemoMode.shared.apply()
        stores = .live
    }

    var body: some Scene {
        WindowGroup {
            // The test host shows no welcome: tests render their own windows over it. Nor do
            // UI tests, which start in demo mode from the launch argument.
            RootView(stores: stores, showsWelcome: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
                     && !stores.demo.fromLaunchArgument)
                .measuresWorkspaceLayout()
                .appMotionPolicy()
                .appPreferences()
                .environment(\.aiServices, ai)
                .environment(\.wgpuPlateView, WGPUPlate.view)
                .environment(AppServices.shared.printer)
                .environment(AppRouter.shared)
                .environment(stores.projects)
                .environment(LibraryDetails.shared)
                .environment(ProblemReports.shared)
                .environment(stores.demo)
                .task { await ai.refresh() }
                .task { ProjectIndex.updateSpotlight() }
                .onOpenURL { AppRouter.shared.open($0) }
                .forgeTipStyle()
        }
        .commands { WorkspaceCommands() }
    }
}
