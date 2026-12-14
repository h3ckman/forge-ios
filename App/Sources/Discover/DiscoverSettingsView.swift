// SPDX-License-Identifier: AGPL-3.0-only
import AuthenticationServices
import CatalogKit
import ForgeUI
import OSLog
import SwiftUI
import TipKit

/// Settings › Discover: other sites to sign in to, and what the person hid (forge D-59,
/// `docs/content-policy.md`).
struct DiscoverSettingsSection: View {
    var sites = DiscoverSites.shared

    var body: some View {
        Section {
            NavigationLink { DiscoverSourcesView(sites: sites) } label: {
                LabeledContent("Sources", value: sites.on.isEmpty ? String(localized: "Thingforge") : String(localized: "\(sites.on.count + 1) on"))
            }
            NavigationLink { HiddenCatalogView(sites: sites) } label: {
                LabeledContent("Hidden", value: "\(sites.hidden.items.count + sites.hidden.creators.count)")
            }
        } header: {
            Text("Discover")
        } footer: {
            Text("Other sites join Discover and Search when you sign in to them. Thingforge talks to each site directly with your account.")
        }
    }
}

/// Each site this build can reach, with sign-in; then sites to browse in Safari.
struct DiscoverSourcesView: View {
    let sites: DiscoverSites
    @Environment(\.webAuthenticationSession) private var session
    @Environment(\.openURL) private var openURL
    @State private var signedIn: Set<CatalogSourceID> = []
    @State private var working: CatalogSourceID?
    @State private var problem: String?
    @Environment(\.appGuides) private var guides
    @State private var cardClosed = false
    /// The sign-in card on Discover and Search: the guides tip `discover.signIn`.
    private var signInTip: GuideTip? { guides?.tip("discover.signIn") }

    var body: some View {
        Form {
            Section {
                LabeledContent("Thingforge", value: String(localized: "Always on"))
                ForEach(sites.sites) { site in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(site.name)
                            Text(signedIn.contains(site.id) && sites.isOn(site) ? "Signed in" : "Not signed in")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if working == site.id {
                            ProgressView()
                        } else if sites.isOn(site) {
                            Button("Sign Out", role: .destructive) { Task { await signOut(site) } }
                        } else {
                            Button("Sign In") { Task { await signIn(site) } }
                        }
                    }
                }
            } header: {
                Text("In Discover and Search")
            } footer: {
                if sites.sites.isEmpty {
                    Text("This build doesn't connect to other sites yet. Browse them in Safari and share a model to Thingforge to save it with its licence.")
                } else {
                    Text("You sign in on the site's own page; Thingforge never sees your password. Searches and downloads go straight from this device to the site, and your sign-in stays on this device.")
                }
            }
            if cardClosed && sites.on.isEmpty && !sites.sites.isEmpty {
                Section {
                    Button("Show the Sign-In Card Again") {
                        Task { await signInTip?.resetEligibility() }
                    }
                } footer: {
                    Text("Discover and Search show it near the top on your next few visits, until you sign in or close it.")
                }
            }
            Section {
                ForEach(DiscoverSites.linkOut, id: \.name) { site in
                    Button { openURL(site.url) } label: {
                        Label(site.name, systemImage: "safari")
                    }
                }
            } header: {
                Text("Browse in Safari")
            } footer: {
                Text("Found a model? Share it to Thingforge to save it with its creator and licence.")
            }
        }
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .task {
            guard let signInTip else { return }
            for await status in signInTip.statusUpdates {
                if case .invalidated(.tipClosed) = status { cardClosed = true } else { cardClosed = false }
            }
        }
        .alert("Couldn't sign in", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(problem ?? "") }
    }

    private func refresh() async {
        var ready: Set<CatalogSourceID> = []
        for site in sites.sites where await sites.isSignedIn(site) { ready.insert(site.id) }
        signedIn = ready
    }

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "catalog")

    private func signIn(_ site: DiscoverSites.Site) async {
        working = site.id
        defer { working = nil }
        do {
            try await sites.signIn(site, using: session)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return
        } catch SiteSignInError.refused(let words) {
            Self.log.error("\(site.name, privacy: .public) refused sign-in: \(words, privacy: .public)")
            problem = String(localized: "\(site.name) didn't sign you in: \(words)")
        } catch {
            Self.log.error("\(site.name, privacy: .public) sign-in failed: \(String(describing: error), privacy: .public)")
            problem = String(localized: "\(site.name) didn't sign you in. Try again, or check the site in Safari.")
        }
        await refresh()
    }

    private func signOut(_ site: DiscoverSites.Site) async {
        working = site.id
        await sites.signOut(site)
        working = nil
        await refresh()
    }
}

/// Models and creators the person hid from Discover and Search, on this device.
struct HiddenCatalogView: View {
    let sites: DiscoverSites

    var body: some View {
        Form {
            if sites.hidden.items.isEmpty && sites.hidden.creators.isEmpty {
                Text("Nothing hidden. Hide a model or a creator from a model's ⋯ menu.")
                    .foregroundStyle(.secondary)
            }
            if !sites.hidden.creators.isEmpty {
                Section("Creators") {
                    ForEach(sites.hidden.creators) { creator in
                        LabeledContent(creator.name, value: creator.source)
                    }
                    .onDelete { offsets in
                        for key in offsets.map({ sites.hidden.creators[$0].key }) { sites.unhide(creator: key) }
                    }
                }
            }
            if !sites.hidden.items.isEmpty {
                Section("Models") {
                    ForEach(sites.hidden.items) { item in Text(item.title) }
                        .onDelete { offsets in
                            for id in offsets.map({ sites.hidden.items[$0].id }) { sites.unhide(item: id) }
                        }
                }
            }
        }
        .navigationTitle("Hidden")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if !(sites.hidden.items.isEmpty && sites.hidden.creators.isEmpty) { EditButton() } }
    }
}
