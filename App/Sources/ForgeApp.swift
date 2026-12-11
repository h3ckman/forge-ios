// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

@main
struct ForgeApp: App {
    @State private var guidance = Guidance(content: .bundled())

    init() { Guidance.configureTips() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .measuresWorkspaceLayout()
                .environment(\.guidance, guidance)
                .forgeTipStyle()
        }
        .commands { WorkspaceCommands() }
    }
}
