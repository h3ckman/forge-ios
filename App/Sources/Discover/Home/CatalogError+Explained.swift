// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation

extension CatalogError {
    /// What went wrong with a source, in a sentence for people; Discover's notes and Search's
    /// failed sections both say it.
    func explained(source name: String) -> String {
        switch self {
        case .needsSignIn:
            String(localized: "Sign in to \(name) again to see its models here.", table: "Discover",
                   comment: "A source failed: it needs the person to sign in again")
        case .rateLimited:
            String(localized: "\(name) asked us to slow down. Try again in a minute.", table: "Discover",
                   comment: "A source failed: it's limiting how often the app asks")
        case .timedOut:
            String(localized: "\(name) didn't answer in time.", table: "Discover", comment: "A source failed: it timed out")
        case .notFound, .unsupported, .unavailable:
            String(localized: "\(name) couldn't load right now.", table: "Discover", comment: "A source failed for another reason")
        }
    }

    /// Whether signing in again is the way back, so the note offers Sign In, not Try Again.
    var offersSignIn: Bool { self == .needsSignIn }

    /// Whether the failure looks like a lost connection rather than the source refusing.
    var isConnection: Bool {
        switch self {
        case .unavailable, .timedOut: true
        default: false
        }
    }
}
