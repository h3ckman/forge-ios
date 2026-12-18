// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// One kind of print notification on or off, with its tile, its line, and "Time Sensitive"
/// for the kinds that break through Focus. Off and fixed while iOS doesn't allow notifications.
struct SettingsNotificationToggle: View {
    let kind: PrintNotificationKind
    let allowed: Bool
    @AppStorage private var isOn: Bool

    init(kind: PrintNotificationKind, allowed: Bool) {
        self.kind = kind
        self.allowed = allowed
        _isOn = AppStorage(wrappedValue: true, kind.settingKey)
    }

    var body: some View {
        Toggle(isOn: allowed ? $isOn : .constant(false)) {
            Label {
                Text(kind.settingsTitle)
                Text(kind.settingsLine)
                if kind.isTimeSensitive {
                    Text("Time Sensitive").font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                IconTile(systemImage: kind.settingsSymbol, color: kind.settingsColor, size: .small)
            }
        }
        .disabled(!allowed)
        .accessibilityIdentifier("notifications.\(kind.settingsID)")
    }
}
