// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

@main
struct ForgeApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .measuresWorkspaceLayout()
        }
        .commands { WorkspaceCommands() }
    }
}
