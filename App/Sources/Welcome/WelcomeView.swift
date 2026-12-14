// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// The first-launch welcome (forge D-49): one screen in Apple's welcome style, the app's
/// icon, what Thingforge does as three rows, the privacy line with Learn more, and Continue.
/// Shown once at first launch and from Settings › Help, where its button reads Done.
struct WelcomeView: View {
    var isRevisit = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var helpPage: HelpPage?

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.horizontal, Tokens.Spacing.xl)
                    .padding(.top, verticalSizeClass == .compact ? Tokens.Spacing.l : Tokens.Spacing.xxl)
                    .padding(.bottom, Tokens.Spacing.l)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) {
                Button { dismiss() } label: {
                    Text(isRevisit ? "Done" : "Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, Tokens.Spacing.xl)
                .padding(.vertical, Tokens.Spacing.m)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
                .background(.bar)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Tokens.Color.background)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $helpPage) { HelpView($0) }
        }
        .presentationDetents([.large])
    }

    private var content: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            VStack(spacing: Tokens.Spacing.l) {
                Image("AppMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: markSize, height: markSize)
                    .clipShape(RoundedRectangle(cornerRadius: markSize * 0.225, style: .continuous))
                    .accessibilityHidden(true)
                Text("Welcome to Thingforge")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                Row(symbol: "sparkles", title: Text("Discover"),
                    message: Text("Find models to print, from Thingforge and the sites you like."))
                Row(symbol: "plus.square.on.square", title: Text("Create"),
                    message: Text("Make a part from a photo, a measurement or a few words."))
                Row(symbol: "printer", title: Text("Slice and print"),
                    message: Text("Slice on this device, then send it to your printer or save the G-code."))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            privacyNote
        }
    }

    /// Apple's privacy line on a welcome screen. It scrolls with the rows, so large text keeps room.
    private var privacyNote: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Image(systemName: "lock.shield")
                .foregroundStyle(Tokens.Color.accent)
                .accessibilityHidden(true)
            Text("Nothing leaves this device unless you choose, and nothing needs an account.")
                .font(.footnote)
                .foregroundStyle(Tokens.Color.Text.secondary)
                .multilineTextAlignment(.center)
            Button("Learn more") { helpPage = HelpPage(.privacy) }
                .font(.footnote)
                .buttonStyle(.borderless)
        }
        .frame(maxWidth: .infinity)
    }

    private var markSize: CGFloat { verticalSizeClass == .compact ? 64 : 96 }

    /// One thing Thingforge does: a symbol, a bold title and one line.
    private struct Row: View {
        let symbol: String
        let title: Text
        let message: Text
        @ScaledMetric(relativeTo: .title) private var symbolWidth = 44

        var body: some View {
            HStack(alignment: .center, spacing: Tokens.Spacing.m) {
                Image(systemName: symbol)
                    .font(.title)
                    .foregroundStyle(Tokens.Color.accent)
                    .frame(width: symbolWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    title.font(.headline)
                    message
                        .font(.subheadline)
                        .foregroundStyle(Tokens.Color.Text.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Whether the welcome has been closed, however it was closed; the tour's tips wait for it.
/// Kept in UserDefaults, so resetting tips doesn't bring the welcome back, and mirrored into
/// a TipKit parameter for the tips' rules.
enum Welcome {
    static let seenKey = "forge.welcome.seen"

    @Parameter(.transient) static var seen: Bool = false

    static var hasBeenSeen: Bool {
        get { UserDefaults.standard.bool(forKey: seenKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: seenKey)
            seen = newValue
        }
    }
}

extension View {
    /// The first-launch welcome (forge D-49): opens once, until it's been closed.
    func welcomeOnFirstLaunch(enabled: Bool = true) -> some View {
        modifier(WelcomeOnFirstLaunch(enabled: enabled))
    }

    /// The welcome as the window's width wants it (forge D-25): a full-screen sheet at
    /// compact width, a form sheet at regular width. Only its button closes it.
    func welcomeSheet(isPresented: Binding<Bool>, isRevisit: Bool = false, onDismiss: (() -> Void)? = nil) -> some View {
        modifier(WelcomeSheet(isPresented: isPresented, isRevisit: isRevisit, onDismiss: onDismiss))
    }
}

private struct WelcomeOnFirstLaunch: ViewModifier {
    let enabled: Bool
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .welcomeSheet(isPresented: $showing) { Welcome.hasBeenSeen = true }
            .task {
                guard enabled, !Welcome.hasBeenSeen else { return }
                showing = true
            }
    }
}

private struct WelcomeSheet: ViewModifier {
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
            .fullScreenCover(isPresented: compact, onDismiss: dismissed) { WelcomeView(isRevisit: isRevisit) }
            .sheet(isPresented: regular, onDismiss: dismissed) {
                WelcomeView(isRevisit: isRevisit)
                    .presentationSizing(.form)
                    .interactiveDismissDisabled()
            }
    }

    /// A size-class change swaps one presentation for the other; only a real close counts.
    private func dismissed() {
        if !isPresented { onDismiss?() }
    }
}
