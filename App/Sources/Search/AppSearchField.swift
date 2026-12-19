// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where Search's field lives, by size class, as Apple pairs them: at compact width on the search
/// tab, which the Search tab in its own circle turns into the field; at regular width on the
/// Search page, in its bar's drawer under the large title. One of the two places carries it,
/// never both (SWIFTUI-49). The Gallery's `SearchFieldPlace`, which the kit doesn't have.
enum SearchFieldPlace {
    case tabView, page

    func carries(in sizeClass: UserInterfaceSizeClass?) -> Bool {
        (sizeClass == .compact) == (self == .tabView)
    }

    /// Where the field goes when this place carries it.
    var placement: SearchFieldPlacement {
        self == .tabView ? .automatic : .navigationBarDrawer(displayMode: .always)
    }
}

/// Search's field in one of its two places (`SearchFieldPlace`): the Gallery's `ShellSearchField`.
/// `isEnabled: false` applies nothing, so the overhaul switch goes in as an argument and the
/// view it modifies keeps its identity (SWIFTUI-14). Pressing Search keeps the query among the
/// recent searches; the submit action has to enclose the field, so it's set here.
///
/// The compact place goes on the search tab's content, not on the `TabView`: there the field
/// followed the selection into another tab's bar once search had been closed or left.
/// `isPresented` lets the root end the search when another tab is chosen.
struct AppSearchField: ViewModifier {
    let place: SearchFieldPlace
    var isEnabled = true
    @Binding var text: String
    var isPresented: Binding<Bool>?
    let prompt: Text
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(SearchRecents.key) private var recents = SearchRecents()

    func body(content: Content) -> some View {
        if isEnabled, place.carries(in: sizeClass) {
            Group {
                if let isPresented {
                    content.searchable(text: $text, isPresented: isPresented, placement: place.placement, prompt: prompt)
                } else {
                    content.searchable(text: $text, placement: place.placement, prompt: prompt)
                }
            }
            .onSubmit(of: .search) { recents.add(text) }
        } else {
            content
        }
    }
}
