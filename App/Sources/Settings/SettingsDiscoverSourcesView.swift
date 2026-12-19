// SPDX-License-Identifier: AGPL-3.0-only
import AuthenticationServices
import CatalogKit
import ForgeUI
import OSLog
import SwiftUI
import TipKit

/// Settings › Discover › Sources (forge D-59): each site this build can reach, with its
/// sign-in, as Settings lists accounts; then sites to browse in Safari.
struct SettingsDiscoverSourcesView: View {
    let sites: DiscoverSites
    @Environment(\.webAuthenticationSession) private var session
    @Environment(\.openURL) private var openURL
    @State private var signedIn: Set<CatalogSourceID> = []
    @State private var working: CatalogSourceID?
    @State private var problem: String?
    @State private var showsProblem = false
    @State private var cardClosed = false
    /// The sign-in card on Discover and Search.
    private let signInTip = DiscoverSignInTip()

    var body: some View {
        Form {
            Section {
                LabeledContent("Thingforge", value: String(localized: "Always On"))
                ForEach(sites.sites) { site in
                    LabeledContent {
                        if working == site.id {
                            ProgressView()
                        } else if sites.isOn(site) {
                            Button("Sign Out", role: .destructive) { Task { await signOut(site) } }
                                .buttonStyle(.borderless)
                        } else {
                            Button("Sign In") { Task { await signIn(site) } }
                                .buttonStyle(.borderless)
                        }
                    } label: {
                        Text(site.name)
                        Text(signedIn.contains(site.id) && sites.isOn(site) ? "Signed In" : "Not Signed In")
                    }
                    .accessibilityIdentifier("sources.site")
                }
            } header: {
                Text("In Discover and Search")
            } footer: {
                if sites.sites.isEmpty {
                    Text("This build doesn't connect to other sites yet. Browse them in Safari and share a model to Thingforge to save it with its license.")
                } else {
                    Text("You sign in on the site's own page; Thingforge never sees your password. Searches and downloads go straight from this device to the site, and your sign-in stays on this device.")
                }
            }
            if cardClosed && sites.on.isEmpty && !sites.sites.isEmpty {
                Section {
                    Button("Show the Sign-In Card Again") {
                        Task { await signInTip.resetEligibility() }
                    }
                } footer: {
                    Text("Discover and Search show it near the top on your next few visits, until you sign in or close it.")
                }
            }
            Section {
                ForEach(DiscoverSites.linkOut, id: \.name) { site in
                    Button { openURL(site.url) } label: {
                        LabeledContent {
                            Image(systemName: "arrow.up.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        } label: {
                            Label(site.name, systemImage: "safari")
                        }
                    }
                }
            } header: {
                Text("Browse in Safari")
            } footer: {
                Text("Found a model? Share it to Thingforge to save it with its creator and license.")
            }
        }
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .task {
            for await status in signInTip.statusUpdates {
                if case .invalidated(.tipClosed) = status { cardClosed = true } else { cardClosed = false }
            }
        }
        .alert("Couldn't Sign In", isPresented: $showsProblem, presenting: problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { problem in
            Text(problem)
        }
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
            show(String(localized: "\(site.name) didn't sign you in: \(words)"))
        } catch {
            Self.log.error("\(site.name, privacy: .public) sign-in failed: \(String(describing: error), privacy: .public)")
            show(String(localized: "\(site.name) didn't sign you in. Try again, or check the site in Safari."))
        }
        await refresh()
    }

    private func show(_ message: String) {
        problem = message
        showsProblem = true
    }

    private func signOut(_ site: DiscoverSites.Site) async {
        working = site.id
        await sites.signOut(site)
        working = nil
        await refresh()
    }
}
