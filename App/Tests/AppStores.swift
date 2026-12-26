// SPDX-License-Identifier: AGPL-3.0-only
@testable import Forge
import SwiftUI

extension View {
    /// The app's shared stores, as `ForgeApp` passes them in.
    func appStores() -> some View {
        environment(AppRouter.shared)
            .environment(ProjectsStore.shared)
            .environment(LibraryDetails.shared)
            .environment(ProblemReports.shared)
            .environment(DemoMode.shared)
            .environment(CreateFlow())
    }
}
