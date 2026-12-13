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

    var id: String { "discover.siteSignIn" }
    var title: Text { Text("Sign in to other sites") }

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

/// The sign-in card near the top of Discover and of Search's Browse page. *Sign In* opens
/// Settings › Discover › Sources; ✕ closes it for good (Settings brings it back). Shows
/// nothing when Settings › Show tips is off, or no site can be reached, or one is signed in.
struct SiteSignInCard: View {
    var model: DiscoverModel = .shared
    /// Space below the card while it shows, so a closed card leaves no gap.
    var spacingBelow: CGFloat = 0
    @Environment(\.appGuides) private var guides
    @State private var shouldDisplay = false
    @State private var showingSources = false
    private let tip = SiteSignInTip()

    var body: some View {
        VStack(spacing: 0) {
            if shouldDisplay, model.invitesSignIn, guides?.showsTips ?? true {
                card.padding(.bottom, spacingBelow)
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

    private var card: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.m) {
            Image(systemName: "person.crop.circle")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 44, height: 44)
                .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.m))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text("See models from \(model.offeredSites.formatted(.list(type: .and)))")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Sign in to each site to browse and search it here. Optional.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Sign In") { showingSources = true }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .padding(.top, Tokens.Spacing.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                tip.invalidate(reason: .tipClosed)
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
            .padding(.top, -Tokens.Spacing.s)
            .padding(.trailing, -Tokens.Spacing.s)
        }
        .padding(Tokens.Spacing.l)
        .background(.background.secondary, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .contain)
    }
}
