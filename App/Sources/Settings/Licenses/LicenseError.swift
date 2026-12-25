// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Why Settings › Licenses can't show something it should.
enum LicenseError: LocalizedError, Equatable {
    case missingText(String)
    case unknownListVersion(Int)
    case missingPackage(String)
    /// The package gave no notices at all.
    case noNotices

    var errorDescription: String? {
        switch self {
        case .missingText(let name):
            String(localized: "The license text \(name) is missing from the app.", comment: "Licenses error: a file's name")
        case .unknownListVersion(let version):
            String(localized: "The app's license list is in format \(version), which it can't read.", comment: "Licenses error")
        case .missingPackage(let name):
            String(localized: "The app's license list doesn't name \(name).", comment: "Licenses error: a package's name")
        case .noNotices:
            String(localized: "This build doesn't carry its license texts.", comment: "Licenses error, under the package's name")
        }
    }
}
