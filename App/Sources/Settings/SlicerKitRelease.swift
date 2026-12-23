// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The SlicerKit release the app pins (`Forge.xcodeproj`, exact version), and the notices the
/// Licenses screen links at that release. SlicerKitOrca ships its engine's `NOTICE.md` only in
/// the source, so the screen links it there. `LicensesTests` fails when the pin in
/// `Package.resolved` moves without this.
enum SlicerKitRelease {
    static let version = "0.5.0"

    private static let source = URL(string: "https://github.com/h3ckman/SlicerKit/blob/\(version)")!

    /// The Orca engine package's notices: OrcaSlicer's AGPL-3.0 and its libraries' licenses.
    static let orcaNotice = source.appending(path: "engines/orca/NOTICE.md")
    /// SlicerKit's own license, MPL-2.0.
    static let license = source.appending(path: "LICENSE")
}
