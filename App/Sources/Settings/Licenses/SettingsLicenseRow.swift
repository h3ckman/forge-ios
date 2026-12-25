// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A thing in Settings' license pages, opening its text: its name and release, with its license
/// under them on a phone and at the trailing edge where there's room.
struct SettingsLicenseRow: View {
    let notice: LicenseNotice
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationLink(value: SettingsRoute.license(notice.id)) {
            if sizeClass == .regular && !typeSize.isAccessibilitySize {
                LabeledContent { license } label: { name }
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    name
                    license.font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var name: Text {
        let release = Text(verbatim: notice.release ?? "").foregroundStyle(.secondary)
        return notice.release == nil ? Text(verbatim: notice.name) : Text("\(Text(verbatim: notice.name)) \(release)")
    }

    private var license: Text { Text(verbatim: notice.license) }
}
