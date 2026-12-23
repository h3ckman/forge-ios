// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Observation
import SwiftUI

/// A request for Settings › Discover › Sources over the current screen: Search's *Sign In* buttons and
/// the sign-in card (the guides tip `discover.signIn`, whose button performs
/// `discover.openSources`) ask for it here, and the screen showing it presents the sheet.
@MainActor @Observable
final class DiscoverSourcesRequest {
    static let shared = DiscoverSourcesRequest()
    var isPresented = false

    func open() { isPresented = true }
}
