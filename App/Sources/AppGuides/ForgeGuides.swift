// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI

/// What the app gives guides content (forge D-49, `design/app-guides/README.md`): the app
/// actions and screens it names, and the facts its rules read. Names are listed in forge's
/// guides README so every app implements the same ones.
@MainActor
enum ForgeGuides {
    /// The one-screen welcome, shown at first launch and from Settings › Help.
    static let welcomeID = "welcome"
    /// Set once the welcome has been closed, however it was closed; the tour's tips wait for it.
    static let welcomeSeen = "welcome.seen"

    enum Action {
        static let exportOnly = "printer.exportOnly"
        /// Settings › Discover › Sources, over the current screen (the sign-in card).
        static let openSources = "discover.openSources"
    }

    /// Sites are offered and none is signed in: the sign-in card may show.
    static let needsSignIn = "discover.needsSignIn"

    /// Every action and screen the app knows, for the content check.
    static let actions: Set<String> = [Action.exportOnly, Action.openSources, AppGuides.showTipsAction, AppGuides.hideTipsAction]
    static let screens: Set<String> = []

    /// Connects guides to the app's services. AI, the printer and tips are asked where
    /// they're first needed, not in the welcome (forge D-49, 2026-12-13).
    static func install(on guides: AppGuides, printers: PrinterLibrary = .shared) {
        guides.performAction = { name in
            switch name {
            case Action.exportOnly:
                printers.select(nil)
            case Action.openSources:
                DiscoverSourcesRequest.shared.open()
            default:
                return false
            }
            return true
        }
    }

    /// Facts that mirror the app's settings, so rules see the current state wherever it was
    /// changed.
    static func update(_ guides: AppGuides, printers: PrinterLibrary = .shared) {
        guides.set("printer.configured", to: printers.selected != nil)
        updateSites(guides)
    }
}

extension ForgeGuides {
    /// Mirrors the sites' sign-in state; Search and Discover call it when it changes.
    static func updateSites(_ guides: AppGuides, sites: DiscoverSites = .shared) {
        guides.set(needsSignIn, to: !sites.sites.isEmpty && sites.on.isEmpty)
    }
}

extension View {
    /// The first-launch welcome (forge D-49): opens once, until it's been closed.
    func welcomeOnFirstLaunch(_ guides: AppGuides?, enabled: Bool = true) -> some View {
        modifier(WelcomeOnFirstLaunch(guides: guides, enabled: enabled))
    }

    /// The welcome as the window's width wants it (forge D-25): a full-screen sheet at
    /// compact width, a form sheet at regular width. Only its button closes it.
    func welcomeSheet(isPresented: Binding<Bool>, guides: AppGuides?, isRevisit: Bool = false,
                      onDismiss: (() -> Void)? = nil) -> some View {
        modifier(WelcomeSheet(isPresented: isPresented, guides: guides, isRevisit: isRevisit, onDismiss: onDismiss))
    }
}

private struct WelcomeOnFirstLaunch: ViewModifier {
    let guides: AppGuides?
    let enabled: Bool
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .welcomeSheet(isPresented: $showing, guides: guides) { guides?.set(ForgeGuides.welcomeSeen, to: true) }
            .task {
                guard enabled, let guides, guides.walkthrough(ForgeGuides.welcomeID) != nil,
                      guides.fact(ForgeGuides.welcomeSeen) != .bool(true) else { return }
                showing = true
            }
    }
}

private struct WelcomeSheet: ViewModifier {
    @Binding var isPresented: Bool
    let guides: AppGuides?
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
            .fullScreenCover(isPresented: compact, onDismiss: dismissed) { welcome }
            .sheet(isPresented: regular, onDismiss: dismissed) {
                welcome
                    .presentationSizing(.form)
                    .interactiveDismissDisabled()
            }
    }

    @ViewBuilder private var welcome: some View {
        if let entry = guides?.walkthrough(ForgeGuides.welcomeID) {
            WelcomeView(entry: entry, isRevisit: isRevisit)
        }
    }

    /// A size-class change swaps one presentation for the other; only a real close counts.
    private func dismissed() {
        if !isPresented { onDismiss?() }
    }
}

/// The welcome's content: the walkthrough sheet with the app's icon as its mark.
struct WelcomeView: View {
    let entry: GuideEntry
    var isRevisit = false

    var body: some View {
        WalkthroughSheet(entry, detents: [.large], mark: Image("AppMark"), isRevisit: isRevisit)
    }
}
