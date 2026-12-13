// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Observation
import SwiftUI

/// Opens Settings › Discover › Sources over the current screen: Search's *Sign In* buttons and
/// the sign-in card (the guides tip `discover.signIn`, whose button performs
/// `discover.openSources`) ask for it here, and the screen showing it presents the sheet.
@MainActor @Observable
final class DiscoverSourcesRequest {
    static let shared = DiscoverSourcesRequest()
    var isPresented = false

    func open() { isPresented = true }
}

extension View {
    /// Presents Settings › Discover › Sources when asked (`DiscoverSourcesRequest`). Only the
    /// visible screen should present it: pass `active: false` for a tab that isn't showing.
    func discoverSourcesSheet(active: Bool = true, request: DiscoverSourcesRequest = .shared) -> some View {
        modifier(DiscoverSourcesSheet(request: request, active: active))
    }
}

private struct DiscoverSourcesSheet: ViewModifier {
    @Bindable var request: DiscoverSourcesRequest
    let active: Bool

    func body(content: Content) -> some View {
        content.sheet(isPresented: Binding(get: { active && request.isPresented }, set: { request.isPresented = $0 })) {
            NavigationStack {
                DiscoverSourcesView(sites: .shared)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { request.isPresented = false }
                        }
                    }
            }
        }
    }
}
