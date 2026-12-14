// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// The first-launch welcome (forge D-49): one screen in the style of Apple's welcome and
/// What's New sheets. The app's icon and a two-line title, three feature rows with symbols in
/// the app's one tint (the same blue as Continue), then the privacy line and Continue pinned
/// at the bottom. Shown once at first launch, and from Settings › Help, where its button
/// reads Done.
struct WelcomeView: View {
    var isRevisit = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var helpPage: HelpPage?

    /// Where the privacy line goes: pinned above the button, unless the screen is short or the
    /// text large, when it scrolls with the rows so the pinned part stays small.
    private var pinsPrivacy: Bool { !isShort && !typeSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.horizontal, Tokens.Spacing.xxl)
                    .padding(.top, isShort ? Tokens.Spacing.l : 56)
                    .padding(.bottom, Tokens.Spacing.xl)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) { footer }
            .scrollBounceBehavior(.basedOnSize)
            .background(Tokens.Color.background)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $helpPage) { page in
                HelpView(page).toolbar(.visible, for: .navigationBar)
            }
        }
        .presentationDetents([.large])
    }

    private var isShort: Bool { verticalSizeClass == .compact }

    private var content: some View {
        VStack(spacing: isShort ? Tokens.Spacing.xl : 44) {
            VStack(spacing: Tokens.Spacing.xl) {
                Image("AppMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: markSize, height: markSize)
                    .clipShape(RoundedRectangle(cornerRadius: markSize * 0.225, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                    .accessibilityHidden(true)
                Text("Welcome to\nThingforge")
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                Row(symbol: "sparkles", title: Text("Discover"),
                    message: Text("Find models to print, from Thingforge and the sites you like."))
                Row(symbol: "plus.square.on.square", title: Text("Create"),
                    message: Text("Make a part from a photo, a measurement or a few words."))
                Row(symbol: "printer", title: Text("Slice and print"),
                    message: Text("Slice on this device, then send it to your printer or save the G-code."))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !pinsPrivacy { privacyNote }
        }
    }

    private var footer: some View {
        VStack(spacing: Tokens.Spacing.l) {
            if pinsPrivacy { privacyNote }
            Button { dismiss() } label: {
                Text(isRevisit ? "Done" : "Continue")
            }
            .actionButton(.primary, fillsWidth: true)
        }
        .padding(.horizontal, Tokens.Spacing.xxl)
        .padding(.top, Tokens.Spacing.m)
        .padding(.bottom, Tokens.Spacing.l)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .background(Tokens.Color.background)
    }

    /// Apple's privacy line: small and centred above the button, with its link.
    private var privacyNote: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Image(systemName: "hand.raised.fill")
                .font(.body)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Nothing leaves this device unless you choose, and nothing needs an account.")
                .font(.footnote)
                .foregroundStyle(Tokens.Color.Text.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Learn More") { helpPage = HelpPage(.privacy) }
                .font(.footnote)
                .buttonStyle(.borderless)
        }
        .frame(maxWidth: .infinity)
    }

    private var markSize: CGFloat { isShort ? 64 : 100 }

    /// One thing Thingforge does: a symbol in the app's tint, a bold title and a line or two.
    private struct Row: View {
        let symbol: String
        let title: Text
        let message: Text
        @ScaledMetric(relativeTo: .title) private var symbolWidth = 44

        var body: some View {
            HStack(alignment: .center, spacing: Tokens.Spacing.l) {
                Image(systemName: symbol)
                    .font(.title.weight(.regular))
                    .foregroundStyle(.tint)
                    .frame(width: symbolWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    title.font(.headline)
                    message
                        .font(.subheadline)
                        .foregroundStyle(Tokens.Color.Text.secondary)
                        .fixedSize(horizontal: false, vertical: true)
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
