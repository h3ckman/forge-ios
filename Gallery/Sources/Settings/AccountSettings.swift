// SPDX-License-Identifier: AGPL-3.0-only
import AuthenticationServices
import ForgeUI
import SwiftUI

/// A sample account, to show how Settings opens with one: signed out, Apple's own Sign in with
/// Apple button; signed in, the person's avatar and name and a page of account details. Nothing
/// is authenticated or sent anywhere: the button only flips the sample state.
@Observable @MainActor final class SampleAccount {
    var isSignedIn: Bool { didSet { defaults.set(isSignedIn, forKey: "settings.sampleAccount.signedIn") } }
    var syncsPins = true

    let name = "Avery Printwell"
    let email = "avery@example.com"
    let memberSince = "2026-12-14"

    var initials: String {
        name.split(separator: " ").compactMap(\.first).map(String.init).joined()
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isSignedIn = defaults.bool(forKey: "settings.sampleAccount.signedIn")
    }
}

/// The section at the top of Settings: the account row when signed in, Sign in with Apple when not.
struct AccountSection: View {
    let account: SampleAccount

    var body: some View {
        Section {
            if account.isSignedIn {
                NavigationLink {
                    AccountPage(account: account)
                } label: {
                    HStack(spacing: Tokens.Spacing.m) {
                        AccountAvatar(initials: account.initials, size: .regular)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(verbatim: account.name).font(.title3.weight(.semibold))
                            Text("Sample Account · Signed in with Apple")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, Tokens.Spacing.xs)
                }
                .accessibilityIdentifier("settings.account")
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    HStack(spacing: Tokens.Spacing.m) {
                        AccountAvatar(initials: nil, size: .regular)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text("Not Signed In").font(.title3.weight(.semibold))
                            Text("Keep pins and recent searches on all your devices.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    SampleSignInButton { account.isSignedIn = true }
                }
                .padding(.vertical, Tokens.Spacing.xs)
            }
        } footer: {
            Text("A sample: signing in only shows the signed-in state. No account is made and nothing leaves the device.")
        }
    }
}

/// Apple's Sign in with Apple button, as it ships. Its own request never runs: the tap goes to
/// the sample, so no authorization sheet appears and no credential is asked for.
private struct SampleSignInButton: View {
    let signIn: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var height = Tokens.Size.hitTarget

    var body: some View {
        SignInWithAppleButton(.signIn) { _ in } onCompletion: { _ in }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: height)
            .allowsHitTesting(false)
            .contentShape(.rect)
            .onTapGesture(perform: signIn)
            .accessibilityElement()
            .accessibilityLabel(Text("Sign in with Apple"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { signIn() }
            .accessibilityIdentifier("settings.account.signIn")
    }
}

/// Initials in a circle, or a person symbol when signed out.
private struct AccountAvatar: View {
    enum Size { case regular, large }

    let initials: String?
    @ScaledMetric private var side: Double

    init(initials: String?, size: Size) {
        self.initials = initials
        _side = ScaledMetric(wrappedValue: size == .regular ? 56 : 88, relativeTo: .title)
    }

    var body: some View {
        ZStack {
            Circle().fill(initials == nil ? AnyShapeStyle(Color.gray.gradient) : AnyShapeStyle(Color.indigo.gradient))
            if let initials {
                Text(verbatim: initials)
                    .font(.system(size: side * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: side * 0.45))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// Settings › Account: the sample's details, its one setting, and Sign Out.
private struct AccountPage: View {
    @Bindable var account: SampleAccount
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsSignOut = false

    var body: some View {
        Form {
            Section {
                VStack(spacing: Tokens.Spacing.s) {
                    AccountAvatar(initials: account.initials, size: .large)
                    Text(verbatim: account.name).font(.title2.weight(.semibold))
                    Text(verbatim: account.email).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            Section {
                LabeledContent("Name", value: account.name)
                LabeledContent("Email", value: account.email)
                LabeledContent("Signed In With") {
                    Label("Apple", systemImage: "apple.logo")
                }
                LabeledContent("Member Since", value: account.memberSince)
            } header: {
                Text("Details")
            }

            Section {
                Toggle(isOn: $account.syncsPins) {
                    Label("Sync Pins and Searches", systemImage: "arrow.triangle.2.circlepath")
                }
                .accessibilityIdentifier("settings.account.sync")
            } footer: {
                Text("Would keep your pinned entries and recent searches the same on every device. In the sample it changes nothing.")
            }

            Section {
                Button("Sign Out", role: .destructive) { confirmsSignOut = true }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("settings.account.signOut")
                    .confirmationDialog("Sign out of the sample account?", isPresented: $confirmsSignOut, titleVisibility: .visible) {
                        Button("Sign Out", role: .destructive) {
                            account.isSignedIn = false
                            dismiss()
                        }
                    } message: {
                        Text("Pins and recent searches stay on this device.")
                    }
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
    }
}
