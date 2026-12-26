// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// One row of Settings › Licenses: a thing the app ships or downloads, with its license's text.
struct LicenseNotice: Identifiable, Sendable {
    /// Whose list the thing is in.
    enum Origin: Hashable { case thingforge, slicerKit, sampo3D }

    struct ID: Hashable {
        let origin: Origin
        /// Its id in that list.
        let component: String
    }

    let id: ID
    let group: LicenseGroup
    let name: String
    let version: String
    /// An SPDX license expression.
    let license: String
    let source: URL
    let text: String

    /// The version where it reads as one ("1.84.0"); nil for a commit, which only the license's page shows.
    var release: String? { version.contains(/[0-9a-f]{40}/) ? nil : version }
}
