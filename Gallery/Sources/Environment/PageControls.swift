// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// Publishes this page's own switches to the top of the Environment sheet, under On This
    /// Page, while the page is on screen:
    ///
    /// ```swift
    /// .pageControls("Glass") {
    ///     Toggle("Together", isOn: $together)
    ///     Picker("Backdrop", selection: $backdrop) { … }
    /// }
    /// ```
    ///
    /// The controls are drawn in the sheet's form, so use form rows (toggles, pickers, sliders,
    /// steppers, buttons) bound to the page's state; they change the page live. The page
    /// shown last wins: pushing a page hides its parent's controls until it's popped.
    func pageControls<Controls: View>(_ title: LocalizedStringResource,
                                      @ViewBuilder _ controls: @escaping @MainActor () -> Controls) -> some View {
        modifier(PublishPageControls(title: title, controls: { AnyView(controls()) }))
    }
}

/// The controls of the pages on screen, in the order they appeared; the sheet shows the last.
@Observable @MainActor final class PageControls {
    struct Page: Identifiable {
        let id: UUID
        let title: LocalizedStringResource
        let controls: @MainActor () -> AnyView
    }

    private(set) var pages: [Page] = []

    /// The page on screen now, or nil when it publishes nothing.
    var current: Page? { pages.last }

    func show(_ page: Page) {
        pages.removeAll { $0.id == page.id }
        pages.append(page)
    }

    func hide(_ id: UUID) {
        pages.removeAll { $0.id == id }
    }
}

private struct PublishPageControls: ViewModifier {
    let title: LocalizedStringResource
    let controls: @MainActor () -> AnyView
    @Environment(PageControls.self) private var registry: PageControls?
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { registry?.show(PageControls.Page(id: id, title: title, controls: controls)) }
            .onDisappear { registry?.hide(id) }
    }
}
