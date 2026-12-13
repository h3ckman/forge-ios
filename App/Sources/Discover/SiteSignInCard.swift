// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// The invitation to sign in to other sites, as a TipKit tip: it shows while sites can be
/// reached and none is signed in, until the person closes it; Settings › Discover › Sources
/// brings it back (forge D-33 update, D-59; round 3, 10.2).
struct SiteSignInTip: Tip {
    /// Whether the invitation applies now. Built with TipKit's non-macro initializer, like
    /// `GuideTip`'s parameter.
    static let invites = Tips.Parameter<Bool>(SiteSignInTip.self, "invites", false)

    /// The sites offered, named in the message.
    var sites: [String] = []

    var id: String { "discover.siteSignIn" }
    var title: Text { Text("Sign in to more sites") }
    var message: Text? { Text("Browse and search \(sites.formatted(.list(type: .and))) here too.") }
    var image: Image? { Image(systemName: "person.crop.circle.badge.plus") }
    var actions: [Action] { [Action(id: "signIn", title: String(localized: "Sign In"))] }

    var rules: [Rule] {
        [Tips.Rule(Self.invites) { invites in
            PredicateExpressions.build_Equal(lhs: PredicateExpressions.build_Arg(invites),
                                             rhs: PredicateExpressions.build_Arg(true))
        }]
    }

    @MainActor static func update(invites: Bool) {
        var parameter = Self.invites
        if parameter.wrappedValue != invites { parameter.wrappedValue = invites }
    }
}

/// The sign-in card near the top of Discover, drawn by TipKit's `TipView` with *Sign In* at
/// its normal size (`InlineActionTipStyle`). *Sign In* opens
/// Settings › Discover › Sources; ✕ closes it for good (Settings brings it back). Shows
/// nothing when Settings › Show tips is off, or no site can be reached, or one is signed in.
struct SiteSignInCard: View {
    var model: DiscoverModel = .shared
    /// Space below the card while it shows, so a closed card leaves no gap.
    var spacingBelow: CGFloat = 0
    @Environment(\.appGuides) private var guides
    @State private var shouldDisplay = false
    @State private var showingSources = false

    private var tip: SiteSignInTip { SiteSignInTip(sites: model.offeredSites) }

    var body: some View {
        VStack(spacing: 0) {
            if shouldDisplay, model.invitesSignIn, guides?.showsTips ?? true {
                TipView(tip) { action in
                    if action.id == "signIn" { showingSources = true }
                }
                .tipViewStyle(InlineActionTipStyle())
                .padding(.bottom, spacingBelow)
            }
        }
        .task(id: model.invitesSignIn) {
            SiteSignInTip.update(invites: model.invitesSignIn)
            for await display in tip.shouldDisplayUpdates { shouldDisplay = display }
        }
        .sheet(isPresented: $showingSources) {
            NavigationStack {
                DiscoverSourcesView(sites: .shared)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showingSources = false } }
                    }
            }
        }
    }
}
