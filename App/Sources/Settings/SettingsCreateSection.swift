// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Settings › Create: whether Create opens on its home or straight into the camera.
struct SettingsCreateSection: View {
    @AppStorage(Preferences.opensCreateOnCamera) private var opensCamera = false

    var body: some View {
        Section {
            Toggle(isOn: $opensCamera) {
                SettingsTileLabel(title: Text("Open Create on the Camera", tableName: "Create", comment: "Settings: opens Create on the camera"),
                                  line: nil, systemImage: "camera.fill", color: .gray)
            }
            .accessibilityIdentifier("settings.create-opens-camera")
        } header: {
            Text("Create", tableName: "Create", comment: "Settings: the Create section's header")
        } footer: {
            Text("Create opens straight into the camera, for people who scan or measure first.", tableName: "Create",
                 comment: "Settings: what Open Create on the Camera does")
        }
    }
}
