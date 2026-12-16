// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// What a content view says when it has nothing to show: a title, a symbol, a line, and the one
/// action that helps.
public struct ContentMessage {
    public struct Action {
        public var title: Text
        public var systemImage: String?
        public var perform: @MainActor () -> Void

        public init(_ title: Text, systemImage: String? = nil, perform: @escaping @MainActor () -> Void) {
            self.title = title
            self.systemImage = systemImage
            self.perform = perform
        }
    }

    public var title: Text
    public var systemImage: String
    public var description: Text?
    public var action: Action?

    public init(_ title: Text, systemImage: String, description: Text? = nil, action: Action? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.description = description
        self.action = action
    }
}

/// Where a content view is in getting its content (`docs/ui-rules.md` rule 22).
public enum ContentPhase {
    /// How loading looks.
    public enum Loading: String, CaseIterable, Sendable {
        /// The placeholder content printing itself in, layer by layer (rule 47): collections,
        /// lists, tables and charts.
        case printing
        /// The placeholder content redacted and still: a card or a page of details.
        case redacted
        /// A spinner where the content will be: one thing loading on its own.
        case spinner
    }

    /// The content.
    case content
    /// Loading, keeping the layout: the placeholder content, printing in or redacted, or a spinner.
    case loading(Loading)
    /// Nothing yet, with the action that fills it.
    case empty(ContentMessage)
    /// It failed: what happened, Retry as the action, and details to show on request.
    case failed(ContentMessage, details: Text?)
    /// The source can't be reached; Retry as the action.
    case offline(ContentMessage)
    /// The app may not use it: what's needed and why, and Open Settings unless the message
    /// brings its own action.
    case denied(ContentMessage)

    /// The phase without its values, for animating between phases.
    public enum Kind: Hashable, Sendable { case content, loading, empty, failed, offline, denied }

    public var kind: Kind {
        switch self {
        case .content: .content
        case .loading: .loading
        case .empty: .empty
        case .failed: .failed
        case .offline: .offline
        case .denied: .denied
        }
    }
}

/// One view for every content view's empty, loading and error states (rule 22). It shows the
/// content when there is some, the placeholder while it loads (printing in, redacted or a
/// spinner in place, so nothing moves when it arrives), and otherwise a
/// `ContentUnavailableView` with the one action that helps, as a tinted button (rule 23).
/// Failures offer Retry and their details; a denied permission offers Open Settings. Phases
/// cross-fade, at once with motion reduced.
public struct ContentStateView<Content: View, Placeholder: View>: View {
    /// Where the message sits: centered on a tab's root, at the top in a sheet (rule 22).
    public enum Placement: Sendable { case centered, top }

    private let phase: ContentPhase
    private let placement: Placement
    private let content: Content
    private let placeholder: Placeholder
    @State private var showsDetails = false
    @Environment(\.forgeMotion) private var motion
    @Environment(\.openURL) private var openURL

    /// - Parameters:
    ///   - placeholder: The content laid out with sample values, shown printing in or redacted
    ///     while it loads; with the spinner it isn't drawn.
    public init(_ phase: ContentPhase, placement: Placement = .centered, @ViewBuilder content: () -> Content,
                @ViewBuilder placeholder: () -> Placeholder) {
        self.phase = phase
        self.placement = placement
        self.content = content()
        self.placeholder = placeholder()
    }

    public var body: some View {
        ZStack {
            switch phase {
            case .content:
                content.transition(.opacity)
            case .loading(let style):
                loading(style).transition(.opacity)
            case .empty(let message), .offline(let message):
                unavailable(message, details: nil).transition(.opacity)
            case .failed(let message, let details):
                unavailable(message, details: details).transition(.opacity)
            case .denied(let message):
                unavailable(message, details: nil, opensSettings: message.action == nil).transition(.opacity)
            }
        }
        .animation(motion.resolve(.forge()), value: phase.kind)
        .onChange(of: phase.kind) { showsDetails = false }
    }

    @ViewBuilder private func loading(_ style: ContentPhase.Loading) -> some View {
        switch style {
        case .printing:
            placeholder.printingPlaceholder(isLoading: true)
        case .redacted:
            placeholder.redacted(reason: .placeholder).allowsHitTesting(false)
                .accessibilityLabel(PrintedLayers.loadingLabel)
        case .spinner:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: placement == .centered ? .infinity : nil)
                .padding(Tokens.Spacing.xl)
        }
    }

    @ViewBuilder private func unavailable(_ message: ContentMessage, details: Text?, opensSettings: Bool = false) -> some View {
        let view = ContentUnavailableView {
            Label { message.title.textRole(.header) } icon: { Image(systemName: message.systemImage) }
        } description: {
            VStack(spacing: Tokens.Spacing.m) {
                if let description = message.description { description.textRole(.body) }
                if showsDetails, let details {
                    details
                        .textRole(.number)
                        .font(.footnote.monospaced())
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Tokens.Spacing.m)
                        .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.m))
                        .textSelection(.enabled)
                        .transition(.opacity)
                }
            }
        } actions: {
            if let action = message.action {
                Button(action: action.perform) {
                    if let systemImage = action.systemImage {
                        Label { action.title.textRole(.button) } icon: { Image(systemName: systemImage) }
                    } else {
                        action.title.textRole(.button)
                    }
                }
                .actionButton(.secondary)
            } else if opensSettings {
                Button(action: openSettings) {
                    Label { Text(Self.openSettingsTitle).textRole(.button) } icon: { Image(systemName: "gear") }
                }
                .actionButton(.secondary)
            }
            if details != nil {
                Button {
                    if let animation = motion.resolve(.forge()) {
                        withAnimation(animation) { showsDetails.toggle() }
                    } else {
                        showsDetails.toggle()
                    }
                } label: {
                    Text(showsDetails ? Self.hideDetailsTitle : Self.showDetailsTitle).textRole(.button)
                }
            }
        }
        switch placement {
        case .centered: view
        case .top:
            VStack(spacing: 0) {
                view.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }

    private static var openSettingsTitle: String {
        String(localized: "Open Settings", bundle: .module, comment: "Permission denied: opens the app's page in Settings")
    }
    private static var showDetailsTitle: String {
        String(localized: "Show Details", bundle: .module, comment: "Error state: shows the technical details")
    }
    private static var hideDetailsTitle: String {
        String(localized: "Hide Details", bundle: .module, comment: "Error state: hides the technical details")
    }
}

public extension ContentStateView where Placeholder == EmptyView {
    /// A content view whose loading is a spinner in place.
    init(_ phase: ContentPhase, placement: Placement = .centered, @ViewBuilder content: () -> Content) {
        self.init(phase, placement: placement, content: content) { EmptyView() }
    }
}

public extension ContentMessage {
    /// The source can't be reached: "Not Connected", with Retry.
    static func offline(_ description: Text? = nil, retry: @escaping @MainActor () -> Void) -> ContentMessage {
        ContentMessage(Text(String(localized: "Not Connected", bundle: .module, comment: "Offline state: title")),
                       systemImage: "wifi.slash", description: description,
                       action: .retry(retry))
    }
}

public extension ContentMessage.Action {
    /// Retry, for a failure or a lost connection (rule 22).
    static func retry(_ perform: @escaping @MainActor () -> Void) -> ContentMessage.Action {
        ContentMessage.Action(Text(String(localized: "Retry", bundle: .module, comment: "Error state: tries again")),
                              systemImage: "arrow.clockwise", perform: perform)
    }
}
