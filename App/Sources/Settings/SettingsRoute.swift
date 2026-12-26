// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The pages Settings pushes, each a value its stack resolves (SWIFTUI-41, 42).
enum SettingsRoute: Hashable {
    case printers
    case notifications
    case ai
    case aiAdvanced
    case discoverSources
    case hidden
    case helpPages
    case helpPage(HelpPage)
    case problemReports
    /// A problem's reports, by `ProblemReportsView.Group`'s id.
    case problemReport(String)
    case performance
    case licenses
    case licenseGroup(LicenseGroup)
    case license(LicenseNotice.ID)
    #if DEBUG
    case recordFrames
    case animationSpeed
    #endif
}
