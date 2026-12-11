// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

@main
struct ForgeApp: App {
    @State private var guidance = Guidance(content: .bundled())
    @State private var ai = AIServices()

    init() {
        Guidance.configureTips()
        PrintNotifier.shared.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .measuresWorkspaceLayout()
                .environment(\.guidance, guidance)
                .environment(\.aiServices, ai)
                .environment(AppServices.shared.printer)
                .task { await ai.refresh() }
                .task { ProjectIndex.updateSpotlight() }
                .onOpenURL { AppRouter.shared.open($0) }
                .forgeTipStyle()
        }
        .commands { WorkspaceCommands() }
    }
}
