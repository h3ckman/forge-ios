// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// The first launch with the rebuilt screens: the welcome once, until it's been closed;
    /// after an update, What's New once. A first install never shows What's New.
    func welcomeScreenOnLaunch(enabled: Bool = true) -> some View {
        modifier(WelcomeScreenOnLaunch(enabled: enabled))
    }

    /// The rebuilt welcome as the window's width wants it (forge D-25): full screen at compact
    /// width, a form sheet at regular width. Only its button closes it.
    func welcomeScreenSheet(isPresented: Binding<Bool>, isRevisit: Bool = false, onDismiss: (() -> Void)? = nil) -> some View {
        modifier(WelcomeScreenSheet(isPresented: isPresented, isRevisit: isRevisit, onDismiss: onDismiss))
    }
}

private struct WelcomeScreenOnLaunch: ViewModifier {
    let enabled: Bool
    @State private var showingWelcome = false
    @State private var showingWhatsNew = false

    func body(content: Content) -> some View {
        content
            .welcomeScreenSheet(isPresented: $showingWelcome) {
                Welcome.hasBeenSeen = true
                WhatsNew.markShown()
            }
            .sheet(isPresented: $showingWhatsNew) {
                WhatsNewView().presentationSizing(.form)
            }
            .task {
                guard enabled else { return }
                if !Welcome.hasBeenSeen {
                    showingWelcome = true
                } else if WhatsNew.isDue() {
                    WhatsNew.markShown()
                    showingWhatsNew = true
                }
            }
    }
}

private struct WelcomeScreenSheet: ViewModifier {
    @Binding var isPresented: Bool
    let isRevisit: Bool
    let onDismiss: (() -> Void)?
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var compact: Binding<Bool> {
        Binding(get: { isPresented && sizeClass != .regular }, set: { if !$0 { isPresented = false } })
    }

    private var regular: Binding<Bool> {
        Binding(get: { isPresented && sizeClass == .regular }, set: { if !$0 { isPresented = false } })
    }

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: compact, onDismiss: dismissed) { WelcomeScreenView(isRevisit: isRevisit) }
            .sheet(isPresented: regular, onDismiss: dismissed) {
                WelcomeScreenView(isRevisit: isRevisit)
                    .presentationSizing(.form)
                    .interactiveDismissDisabled()
            }
    }

    /// A size-class change swaps one presentation for the other; only a real close counts.
    private func dismissed() {
        if !isPresented { onDismiss?() }
    }
}
