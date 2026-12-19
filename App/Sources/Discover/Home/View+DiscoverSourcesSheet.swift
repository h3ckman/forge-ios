// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// Presents Discover's sources when asked (`DiscoverSourcesRequest`): the sign-in card's
    /// Sign In and a failed site's note ask for it. Only the visible tab presents it: pass
    /// `active: false` for a tab that isn't showing.
    func rebuiltDiscoverSourcesSheet(active: Bool, request: DiscoverSourcesRequest, sites: DiscoverSites) -> some View {
        modifier(RebuiltDiscoverSourcesSheet(request: request, active: active, sites: sites))
    }
}

/// The request is shared by every tab and the sheet belongs to one, so the sheet's own state
/// mirrors it both ways: a request shows the sheet on the active tab, and closing the sheet
/// clears the request. That keeps the presentation a plain `@State` binding (no hand-made
/// `Binding(get:set:)`, SWIFTUI-52).
private struct RebuiltDiscoverSourcesSheet: ViewModifier {
    let request: DiscoverSourcesRequest
    let active: Bool
    let sites: DiscoverSites
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) { DiscoverSourcesSheetView(sites: sites) }
            .onChange(of: active && request.isPresented, initial: true) { _, asked in
                if asked != isPresented { isPresented = asked }
            }
            .onChange(of: isPresented) { _, shown in
                if !shown, active, request.isPresented { request.isPresented = false }
            }
    }
}
