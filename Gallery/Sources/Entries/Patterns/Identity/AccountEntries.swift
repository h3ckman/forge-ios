// SPDX-License-Identifier: AGPL-3.0-only
import AuthenticationServices
import ForgeUI
import PhotosUI
import SwiftUI
import UIKit

// Starter pattern 21: profile and account. A mock account only: nothing is authenticated, sent
// or stored, and Sign in with Apple's own request never runs. The catalog sites (forge D-59)
// are rows named in words, with no logos.

private let accountRules = [8, 21, 22, 25, 26, 42, 43, 44]

extension IdentityPatternEntries {
    static let accountRow = GalleryEntry(
        id: "kit.account-row", name: "Account Row",
        summary: "The top of Settings: signed out with Sign in with Apple, signing in, signed in with an avatar, syncing, and an error.",
        group: .formsAndInput, layer: .pattern, status: .needsReview,
        variants: [Variant("signed-out", "Signed Out"), Variant("signing-in", "Signing In"), Variant("signed-in", "Signed In"),
                   Variant("syncing", "Syncing"), Variant("error", "Error"),
                   Variant("tour", "Sign-In Flow", note: "Tap Sign in with Apple: signing in, a first sync, then signed in.")],
        controls: [.toggle("photo", "Avatar photo", true), .textLength],
        rules: accountRules,
        builtFrom: ["SignInWithAppleButton", ".signInWithAppleButtonStyle", "ProfileAvatar", "Form", "Section",
                    "NavigationLink(value:)", ".navigationDestination(for:)", "ProgressView", "Label", ".symbolEffect(.rotate)", ".contentTransition(.opacity)"],
        usedIn: ["Settings", "The Gallery's own Settings"],
        whenToUse: "The first section of Settings: who's signed in and whether their things are in step, in words and in the avatar's badge.",
        whenNotToUse: "Asking someone to sign in before they can use a feature: every feature works signed out (forge D-36).",
        motion: """
            The avatar's sync badge turns while syncing and scales in or out as the status changes; the row's line \
            cross-fades. With Reduce Motion the badge stays still and the line changes at once.
            """,
        snippet: """
        Section {
            NavigationLink(value: SettingsPage.account) {
                HStack {
                    ProfileAvatar(initials: account.initials, photo: account.photo, color: .indigo, status: status)
                    VStack(alignment: .leading) { Text(account.name); Text(statusLine).foregroundStyle(.secondary) }
                }
            }
        }
        // at the stack's root:
        .navigationDestination(for: SettingsPage.self) { _ in AccountPage() }
        """,
        stage: .fill(minHeight: 260), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        AccountRowStage(context: context)
    }

    static let accountPage = GalleryEntry(
        id: "kit.account-page", name: "Account Page",
        summary: "Settings › Account: the avatar and a photo from Photos, sync, the catalog sites' sign-ins, Sign Out, and Delete Account.",
        group: .formsAndInput, layer: .pattern, status: .needsReview,
        variants: [Variant("signed-in", "Signed In"), Variant("syncing", "Syncing"), Variant("error", "Sync Error")],
        states: [.full, .loading],
        controls: [.textLength],
        rules: accountRules,
        builtFrom: ["Form", "LabeledContent", "Toggle", "PhotosPicker", "ProfileAvatar", "CatalogSiteRow", ".confirmationDialog",
                    ".alert", "ProgressView", "Button(role: .destructive)"],
        usedIn: ["Settings › Account"],
        whenToUse: "Everything about the account in one page, with leaving it (Sign Out) and ending it (Delete Account) at the bottom, each confirmed.",
        whenNotToUse: "App settings that don't belong to the account: they stay in Settings' own sections.",
        motion: "Pushed from the account row. Sync progress fills smoothly; catalog rows cross-fade between states. With Reduce Motion, changes are instant.",
        snippet: """
        Form {
            Section { PhotosPicker(selection: $item, matching: .images) { ProfileAvatar(…, size: .large) } }
            Section("Catalog Sites") { ForEach(sites) { CatalogSiteRow(site: Text($0.name), …) } }
            Section { Button("Delete Account", role: .destructive) { confirmsDelete = true } }
        }
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        AccountPageStage(context: context)
    }

    static let catalogSignIns = GalleryEntry(
        id: "kit.catalog-sign-ins", name: "Catalog Sign-Ins",
        summary: "Printables, Thingiverse and MakerWorld as rows in words: not connected, connecting, connected, and expired.",
        group: .formsAndInput, layer: .component, status: .needsReview,
        variants: [Variant("mixed", "Mixed"), Variant("none", "None Connected"), Variant("all", "All Connected")],
        states: [.full, .loading, .error, .disabled],
        controls: [.textLength],
        rules: [22, 25, 42, 43, 44],
        builtFrom: ["CatalogSiteRow", "LabeledContent", "Menu", ".actionButton(.secondary)", "ProgressView",
                    "ASWebAuthenticationSession (in the app)"],
        usedIn: ["Settings › Account › Catalog Sites", "Discover's Sign In prompts"],
        whenToUse: "Connecting Thingforge to a catalog site's own account (forge D-59), so likes and collections come along. Each site is a word and a neutral globe: never its logo or colors.",
        whenNotToUse: "Browsing a site: Discover works signed out. Never ask for a site's password in the app: its own sign-in page opens.",
        motion: "A row cross-fades from Sign In to a spinner to the connected check. With Reduce Motion it changes at once.",
        snippet: """
        CatalogSiteRow(site: Text("Printables"), detail: Text("Likes, collections and your own uploads"),
                       connection: .connected(username: "avery.prints"), connect: signIn, disconnect: signOut)
        """,
        stage: .fill(minHeight: 280), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CatalogSignInsStage(context: context)
    }

    static let deleteAccount = GalleryEntry(
        id: "kit.delete-account", name: "Delete Account",
        summary: "Deleting the account: destructive, confirmed, saying what goes and what stays, then deleting and done.",
        group: .presentations, layer: .pattern, status: .needsReview,
        variants: [Variant("confirm", "Confirm"), Variant("deleting", "Deleting"), Variant("deleted", "Deleted")],
        states: [.full, .error],
        controls: [.textLength],
        rules: [21, 22, 23, 43],
        builtFrom: [".alert", "Button(role: .destructive)", "Button(role: .cancel)", "ProgressView", "ContentUnavailableView",
                    ".interactiveDismissDisabled"],
        usedIn: ["Settings › Account"],
        whenToUse: "Ending the account for good, as the App Store asks every app with accounts to offer. The alert names what's deleted and what stays on the device.",
        whenNotToUse: "Signing out, which keeps the account: that's a confirmation dialog, not this.",
        motion: "The alert appears with the system's own motion; deleting shows a spinner in place of the button, then the signed-out page. With Reduce Motion it fades.",
        snippet: """
        .alert("Delete your account?", isPresented: $confirmsDelete) {
            Button("Delete Account", role: .destructive) { delete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your pins and synced searches are deleted from iCloud. Printers and projects stay on this \\(UIDevice.current.localizedModel).")
        }
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        DeleteAccountStage(context: context)
    }
}

// MARK: - Shared

/// The device the Gallery runs on, in the system's words ("iPhone", "iPad"), for what stays on it.
@MainActor private var thisDevice: String { UIDevice.current.localizedModel }

private extension AccountStatus {
    init(variant: String) {
        switch variant {
        case "signed-out": self = .signedOut
        case "signing-in": self = .signingIn
        case "syncing": self = .syncing(progress: 0.4)
        case "error": self = .error
        default: self = .signedIn
        }
    }
}

/// Apple's Sign in with Apple button, as it ships. Its request never runs: the tap goes to the
/// sample, so no authorization sheet appears and no credential is asked for.
private struct SampleAppleButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var height = Tokens.Size.hitTarget

    var body: some View {
        SignInWithAppleButton(.signIn) { _ in } onCompletion: { _ in }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: height)
            .allowsHitTesting(false)
            .contentShape(.rect)
            .onTapGesture(perform: action)
            .accessibilityElement()
            .accessibilityLabel(Text("Sign in with Apple"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// The account's summary: avatar, name and the status in words.
private struct AccountSummary: View {
    let context: EntryContext
    let status: AccountStatus
    let photo: Image?

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(status == .signedOut ? context.text("Not Signed In") : context.text(Samples.Account.name, long: "\(Samples.Account.name), Workshop"))
                    .font(.title3.weight(.semibold))
                statusLine
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
        } icon: {
            ProfileAvatar(initials: status == .signedOut ? nil : Samples.Account.initials, photo: status == .signedOut ? nil : photo,
                          color: Samples.Account.color.color, status: status)
        }
        .labelStyle(.titleAndIcon)
        .padding(.vertical, Tokens.Spacing.xs)
        .paced(value: status)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var statusLine: some View {
        switch status {
        case .signedOut: Text(context.text("Keep pins and searches on all your devices."))
        case .signingIn: Label(context.text("Signing in…"), systemImage: "person.badge.key")
        case .signedIn: Text(context.text("Up to date · Signed in with Apple"))
        case .syncing: Label(context.text("Syncing 12 changes…"), systemImage: "arrow.triangle.2.circlepath")
        case .error:
            Label {
                Text(context.text("Couldn't sync. Tap to see why."))
            } icon: {
                Image(systemName: "exclamationmark.icloud.fill").foregroundStyle(.red)
            }
        }
    }
}

// MARK: - Row

private struct AccountRowStage: View {
    let context: EntryContext
    @State private var status: AccountStatus
    @State private var photo: Image?

    /// The stage is pushed content: the Gallery's stacks don't know this page.
    private enum Route: Hashable { case account }

    init(context: EntryContext) {
        self.context = context
        _status = State(initialValue: context.variant == "tour" ? .signedOut : AccountStatus(variant: context.variant))
    }

    var body: some View {
        Form {
            Section {
                if status == .signedOut || status == .signingIn {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                        AccountSummary(context: context, status: status, photo: nil)
                        if status == .signingIn {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            SampleAppleButton { signIn() }
                                .accessibilityIdentifier(context.id("signIn"))
                        }
                    }
                } else {
                    NavigationLink(value: Route.account) {
                        AccountSummary(context: context, status: status, photo: context.flag("photo") ? photo : nil)
                    }
                    if status == .error {
                        Button(context.text("Try Again"), systemImage: "arrow.clockwise") { sync() }
                    }
                }
            } footer: {
                Text(context.text("A sample: nothing is signed in, synced or sent anywhere."))
            }
            Section {
                Label(context.text("Printers"), systemImage: "printer.fill")
                Label(context.text("Appearance"), systemImage: "paintpalette.fill")
            }
        }
        .navigationDestination(for: Route.self) { _ in Text(context.text("Account")) }
        .task { photo = SampleAvatar.image() }
        .onChange(of: context.variant) { status = context.variant == "tour" ? .signedOut : AccountStatus(variant: context.variant) }
        .formsStageHeight(320)
    }

    private func signIn() {
        status = .signingIn
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            sync()
        }
    }

    private func sync() {
        status = .syncing(progress: nil)
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            status = .signedIn
        }
    }
}

// MARK: - Page

private struct AccountPageStage: View {
    let context: EntryContext
    @State private var status: AccountStatus
    @State private var photo: Image?
    @State private var item: PhotosPickerItem?
    @State private var syncs = true
    @State private var sites: [String: CatalogConnection] = ["printables": .connected(username: "avery.prints"),
                                                             "thingiverse": .notConnected, "makerworld": .expired]
    @State private var confirmsSignOut = false
    @State private var confirmsDelete = false
    @State private var signedOut = false

    init(context: EntryContext) {
        self.context = context
        _status = State(initialValue: AccountStatus(variant: context.variant))
    }

    var body: some View {
        NavigationStack {
            if signedOut {
                ContentUnavailableView {
                    Label(context.text("Signed Out"), systemImage: "person.crop.circle.badge.checkmark")
                } description: {
                    Text(context.text("Your printers and projects are still on this \(thisDevice)."))
                } actions: {
                    Button(context.text("Sign In Again")) { signedOut = false }.actionButton(.primary)
                }
            } else {
                form
            }
        }
        .task { photo = SampleAvatar.image() }
    }

    private var form: some View {
        Form {
            Section {
                VStack(spacing: Tokens.Spacing.s) {
                    // As Contacts does: the picture, and Edit under it in the tint.
                    let (photo, status, edit) = (photo, status, context.text("Edit"))
                    PhotosPicker(selection: $item, matching: .images) {
                        AvatarEditLabel(photo: photo, status: status, edit: edit)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text(context.text("Change Photo")))
                    Text(context.text(Samples.Account.name)).font(.title2.weight(.semibold))
                    Text(verbatim: Samples.Account.email).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            .onChange(of: item) {
                guard let item else { return }
                Task { photo = try? await item.loadTransferable(type: Image.self) ?? photo }
            }

            Section {
                Toggle(isOn: $syncs) {
                    Label(context.text("Sync Pins and Searches"), systemImage: "arrow.triangle.2.circlepath")
                }
                switch status {
                case .syncing:
                    LabeledContent(context.text("Syncing")) { ProgressView(value: 0.4).frame(maxWidth: 120) }
                case .error:
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text("Couldn't sync"))
                            Text(context.text("iCloud is full. Free up space, then try again.")).font(.footnote).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "exclamationmark.icloud.fill").foregroundStyle(.red)
                    }
                    Button(context.text("Try Again")) { status = .signedIn }
                default:
                    LabeledContent(context.text("Last Synced"), value: context.date(Samples.Account.lastSynced))
                }
            } footer: {
                Text(context.text("Pins and searches sync through your iCloud. Printers and projects live in your files."))
            }

            Section {
                ForEach(Samples.catalogSites) { site in
                    CatalogSiteRow(site: Text(site.name), detail: Text(context.text(site.detail)),
                                   connection: sites[site.id] ?? .notConnected,
                                   connect: { connect(site) }, disconnect: { sites[site.id] = .notConnected })
                }
            } header: {
                Text(context.text("Catalog Sites"))
            } footer: {
                Text(context.text("Signing in brings your likes and collections into Discover. Each site's own page asks for your password; Thingforge never sees it."))
            }

            Section {
                LabeledContent(context.text("Signed In With")) { Label(context.text("Apple"), systemImage: "apple.logo") }
                Button(context.text("Sign Out")) { confirmsSignOut = true }
                    .confirmationDialog(context.text("Sign out?"), isPresented: $confirmsSignOut, titleVisibility: .visible) {
                        Button(context.text("Sign Out"), role: .destructive) { signedOut = true }
                    } message: {
                        Text(context.text("Pins and searches stay on this \(thisDevice) and stop syncing."))
                    }
            }

            Section {
                Button(context.text("Delete Account…"), role: .destructive) { confirmsDelete = true }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(context.id("delete"))
            } footer: {
                Text(context.text("Deletes your account and everything synced with it. Your files stay where they are."))
            }
        }
        .redacted(reason: context.state == .loading ? .placeholder : [])
        .navigationTitle(context.text("Account"))
        .toolbarTitleDisplayMode(.inline)
        .deleteAccountAlert(context: context, isPresented: $confirmsDelete) { signedOut = true }
    }

    private func connect(_ site: Samples.CatalogSite) {
        sites[site.id] = .connecting
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            sites[site.id] = .connected(username: site.username)
        }
    }
}

/// The avatar with Edit under it, as PhotosPicker's label.
private struct AvatarEditLabel: View {
    let photo: Image?
    let status: AccountStatus
    let edit: String

    var body: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            ProfileAvatar(initials: Samples.Account.initials, photo: photo, color: Samples.Account.color.color,
                          status: status, size: .large)
            Text(edit).font(.subheadline).foregroundStyle(.tint)
        }
    }
}

private extension View {
    @MainActor func deleteAccountAlert(context: EntryContext, isPresented: Binding<Bool>, onDelete: @escaping () -> Void) -> some View {
        alert(context.text("Delete your account?"), isPresented: isPresented) {
            Button(context.text("Delete Account"), role: .destructive, action: onDelete)
            Button(context.text("Cancel"), role: .cancel) {}
        } message: {
            Text(context.text("Your pins, synced searches and catalog sign-ins are deleted for good. Printers and projects stay on this \(thisDevice)."))
        }
    }
}

// MARK: - Catalog sign-ins

private struct CatalogSignInsStage: View {
    let context: EntryContext
    @State private var sites: [String: CatalogConnection]

    init(context: EntryContext) {
        self.context = context
        var start: [String: CatalogConnection] = switch context.variant {
        case "none": [:]
        case "all": Dictionary(uniqueKeysWithValues: Samples.catalogSites.map { ($0.id, .connected(username: $0.username)) })
        default: ["printables": .connected(username: "avery.prints"), "makerworld": .expired]
        }
        if context.state == .loading { start["thingiverse"] = .connecting }
        if context.state == .error { start["printables"] = .expired }
        _sites = State(initialValue: start)
    }

    var body: some View {
        Form {
            Section {
                ForEach(Samples.catalogSites) { site in
                    CatalogSiteRow(site: Text(site.name), detail: Text(context.text(site.detail, long: "\(site.detail), so they show in Discover")),
                                   connection: sites[site.id] ?? .notConnected,
                                   connect: { connect(site) }, disconnect: { sites[site.id] = .notConnected })
                }
            } header: {
                Text(context.text("Catalog Sites"))
            } footer: {
                if context.state == .error {
                    Label(context.text("Printables signed you out. Sign in again to keep your collections in Discover."),
                          systemImage: "exclamationmark.triangle.fill")
                } else if context.state == .disabled || context.isOffline {
                    Text(context.text("You're offline. Signing in needs a connection."))
                } else {
                    Text(context.text("Each site's own page asks for your password; Thingforge never sees it."))
                }
            }
        }
        .disabled(context.state == .disabled || context.isOffline)
        .formsStageHeight(300)
        .accessibilityIdentifier(context.id("form"))
    }

    private func connect(_ site: Samples.CatalogSite) {
        sites[site.id] = .connecting
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            sites[site.id] = .connected(username: site.username)
        }
    }
}

// MARK: - Delete

private struct DeleteAccountStage: View {
    enum Phase { case account, deleting, deleted }

    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var phase: Phase
    @State private var confirms = false
    /// The deletion failed: the page says so and offers Retry (rule 22).
    @State private var failed: Bool
    /// The account is gone, but one catalog site couldn't be signed out of.
    @State private var signOutFailed: Bool
    @State private var retryingSignOut = false
    @State private var attempts: Int

    /// The Error state opens on the failure: a deletion that didn't go through (Confirm and
    /// Deleting), or one that did but left a catalog site signed in (Deleted). Retry succeeds.
    init(context: EntryContext) {
        self.context = context
        let error = context.state == .error
        let phase: Phase = switch context.variant {
        case "deleting": error ? .account : .deleting
        case "deleted": .deleted
        default: .account
        }
        _phase = State(initialValue: phase)
        _failed = State(initialValue: error && phase == .account)
        _signOutFailed = State(initialValue: error && phase == .deleted)
        _attempts = State(initialValue: error ? 1 : 0)
    }

    var body: some View {
        NavigationStack {
            Group {
                if phase == .deleted {
                    ContentUnavailableView {
                        Label(context.text("Account Deleted"), systemImage: "checkmark.circle")
                    } description: {
                        Text(context.text("Everything synced with it is gone. Your printers and projects are still on this \(thisDevice)."))
                        if signOutFailed {
                            Label(context.text("Couldn't sign out of Printables on this \(thisDevice). Its own sign-in is still saved here."),
                                  systemImage: "exclamationmark.triangle.fill")
                                .symbolRenderingMode(.multicolor)
                        }
                    } actions: {
                        if signOutFailed {
                            if retryingSignOut {
                                ProgressView().accessibilityLabel(Text(context.text("Signing out")))
                            } else {
                                Button(context.text("Retry"), systemImage: "arrow.clockwise") { retrySignOut() }
                                    .actionButton(.secondary)
                                    .accessibilityIdentifier(context.id("retry"))
                            }
                        }
                        Button(context.text("Done")) { phase = .account }.actionButton(.primary)
                    }
                } else {
                    Form {
                        if failed {
                            Section {
                                Label(context.text("Couldn't delete your account: Thingforge couldn't reach iCloud. Nothing was deleted."),
                                      systemImage: "exclamationmark.triangle.fill")
                                    .symbolRenderingMode(.multicolor)
                                Button(context.text("Retry"), systemImage: "arrow.clockwise") { delete() }
                                    .accessibilityIdentifier(context.id("retry"))
                            }
                        }
                        Section {
                            AccountSummary(context: context, status: .signedIn, photo: nil)
                        }
                        Section {
                            if phase == .deleting {
                                LabeledContent(context.text("Deleting Account…")) { ProgressView() }
                            } else {
                                Button(context.text("Delete Account…"), role: .destructive) { confirms = true }
                                    .frame(maxWidth: .infinity)
                                    .accessibilityIdentifier(context.id("delete"))
                            }
                        } footer: {
                            Text(context.text("Deletes your account and everything synced with it. Your files stay where they are."))
                        }
                    }
                    .disabled(phase == .deleting)
                }
            }
            .navigationTitle(context.text("Account"))
            .toolbarTitleDisplayMode(.inline)
        }
        .deleteAccountAlert(context: context, isPresented: $confirms) { delete() }
        .onAppear { if presentsOnAppear, phase == .account, !failed { confirms = true } }
    }

    private func delete() {
        phase = .deleting
        failed = false
        let fails = context.state == .error && attempts == 0
        attempts += 1
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            if fails {
                phase = .account
                failed = true
            } else {
                phase = .deleted
            }
        }
    }

    private func retrySignOut() {
        retryingSignOut = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            retryingSignOut = false
            signOutFailed = false
        }
    }
}
