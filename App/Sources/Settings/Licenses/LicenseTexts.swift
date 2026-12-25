// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The texts of our own licenses, from the app's `Licenses` folder (`App/Resources/Licenses`):
/// copies of the repo's `LICENSE` and of its MPL-2.0 packages', which `LicensesTests` compares.
enum LicenseTexts {
    enum File: String {
        case agpl = "AGPL-3.0-only"
        case mpl = "MPL-2.0"

        /// The SPDX id the file is named for.
        var license: String { rawValue }
    }

    static func read(_ file: File) throws -> String {
        guard let url = Bundle.main.url(forResource: file.rawValue, withExtension: "txt", subdirectory: "Licenses") else {
            throw LicenseError.missingText(file.rawValue)
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
