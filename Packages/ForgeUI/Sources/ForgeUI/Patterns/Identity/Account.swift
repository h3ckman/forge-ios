// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where an account is: what the profile row, its avatar's badge and the account page show.
public enum AccountStatus: Hashable, Sendable {
    case signedOut
    case signingIn
    case signedIn
    /// Sending and fetching; `progress` from 0 to 1 when known.
    case syncing(progress: Double?)
    /// The last sync or sign-in failed; the message says what to do.
    case error

    /// The symbol for the badge on the avatar, if the status has one.
    var badgeSymbol: String? {
        switch self {
        case .signedOut, .signedIn: nil
        case .signingIn, .syncing: "arrow.triangle.2.circlepath"
        case .error: "exclamationmark"
        }
    }
}

/// A person's picture: their photo, their initials on a gradient, or a person symbol when no
/// one is signed in, as Settings shows the Apple Account. A small badge on its edge shows a sync
/// running (turning, unless Reduce Motion) or a problem (in red, with a symbol: rule 42). The
/// avatar is decoration beside the name; the row speaks the status in words.
public struct ProfileAvatar: View {
    public enum Size: Sendable, CaseIterable { case small, regular, large }

    private let initials: String?
    private let photo: Image?
    private let color: Color
    private let status: AccountStatus
    @ScaledMetric private var side: Double
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - initials: nil draws the signed-out person symbol.
    ///   - color: the initials' gradient: an identity color the person picked, or one from their name.
    public init(initials: String?, photo: Image? = nil, color: Color = .gray, status: AccountStatus = .signedIn,
                size: Size = .regular) {
        self.initials = initials
        self.photo = photo
        self.color = color
        self.status = status
        switch size {
        case .small: _side = ScaledMetric(wrappedValue: 32, relativeTo: .body)
        case .regular: _side = ScaledMetric(wrappedValue: 56, relativeTo: .title)
        case .large: _side = ScaledMetric(wrappedValue: 88, relativeTo: .largeTitle)
        }
    }

    public var body: some View {
        ZStack {
            if let photo {
                Color.clear.overlay { photo.resizable().scaledToFill() }
            } else if let initials {
                Circle().fill(color.gradient)
                Text(verbatim: initials)
                    .font(.system(size: side * 0.38, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
            } else {
                Circle().fill(Color.gray.gradient)
                Image(systemName: "person.fill")
                    .font(.system(size: side * 0.46))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: side, height: side)
        .clipShape(.circle)
        .overlay(alignment: .bottomTrailing) { badge }
        .paced(value: status)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var badge: some View {
        if let symbol = status.badgeSymbol {
            let isError = status == .error
            Image(systemName: symbol)
                .font(.system(size: side * 0.17, weight: .bold))
                .foregroundStyle(.white)
                .symbolEffect(.rotate, options: .repeat(.continuous), isActive: !isError && !motion.reduced)
                .frame(width: side * 0.34, height: side * 0.34)
                .background(isError ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint), in: .circle)
                .overlay { Circle().strokeBorder(.background, lineWidth: max(2, side * 0.04)) }
                .transition(motion.transition(.scale.combined(with: .opacity)))
        }
    }
}

/// How Thingforge is connected to a catalog site's own account (forge D-59).
public enum CatalogConnection: Hashable, Sendable {
    case notConnected
    case connecting
    /// Signed in as `username`.
    case connected(username: String)
    /// The site's sign-in has run out; signing in again restores it.
    case expired
}

/// One catalog site's sign-in in the account page: the site's name in words and a neutral
/// symbol, never its logo or colors (forge D-59), what the connection allows, and the action
/// that fits its state. The site's own sign-in opens in `ASWebAuthenticationSession`; this row
/// only shows where it stands.
public struct CatalogSiteRow: View {
    private let site: Text
    private let detail: Text
    private let connection: CatalogConnection
    private let connect: () -> Void
    private let disconnect: () -> Void

    /// - Parameters:
    ///   - site: the site's name: "Printables".
    ///   - detail: what signing in allows there: "Likes, collections and your own uploads".
    public init(site: Text, detail: Text, connection: CatalogConnection, connect: @escaping () -> Void,
                disconnect: @escaping () -> Void) {
        self.site = site
        self.detail = detail
        self.connection = connection
        self.connect = connect
        self.disconnect = disconnect
    }

    public var body: some View {
        LabeledContent {
            switch connection {
            case .notConnected:
                Button(action: connect) { Text("Sign In", bundle: .module) }
                    .actionButton(.secondary)
            case .connecting:
                ProgressView()
            case .connected:
                Menu {
                    Button(role: .destructive, action: disconnect) {
                        Label { Text("Sign Out", bundle: .module) } icon: { Image(systemName: "rectangle.portrait.and.arrow.right") }
                    }
                } label: {
                    Label { Text("Connected", bundle: .module) } icon: { Image(systemName: "checkmark.circle.fill") }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.green)
                        .imageScale(.large)
                }
                .accessibilityLabel(Text("Connected", bundle: .module))
            case .expired:
                Button(action: connect) { Text("Sign In Again", bundle: .module) }
                    .actionButton(.secondary)
            }
        } label: {
            Label {
                site
                status
            } icon: {
                Image(systemName: "globe")
            }
        }
        .paced(value: connection)
    }

    @ViewBuilder private var status: some View {
        switch connection {
        case .notConnected, .connecting:
            detail
        case .connected(let username):
            Text("Signed in as \(username)", bundle: .module)
        case .expired:
            Label { Text("Sign-in expired", bundle: .module) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                .foregroundStyle(.orange)
        }
    }
}

#Preview("Avatars") {
    HStack {
        ProfileAvatar(initials: nil, status: .signedOut)
        ProfileAvatar(initials: "AP", color: .indigo, status: .signedIn)
        ProfileAvatar(initials: "AP", color: .indigo, status: .syncing(progress: nil))
        ProfileAvatar(initials: "AP", color: .indigo, status: .error, size: .large)
    }
}
