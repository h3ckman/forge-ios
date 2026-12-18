// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit
import UserNotifications

/// Settings › Notifications, after Settings › Notifications for an app: where to allow them
/// while iOS has them off, then one switch per kind with its tile and line, and the Live
/// Activity. Until iOS allows notifications, their switches show off and can't change:
/// nothing would arrive, whatever they said.
struct SettingsNotificationsView: View {
    @State private var status: UNAuthorizationStatus?
    @AppStorage(PrintActivityController.settingKey) private var liveActivity = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            if status == .denied {
                Section {
                    Button("Allow Notifications in Settings") { openSettings() }
                        .accessibilityIdentifier("notifications.open-settings")
                } footer: {
                    Text("Notifications for Thingforge are off in iOS Settings. Turn them on there to choose which ones you get.")
                }
            } else if status != nil, !allowed {
                Section {
                    Button("Allow Notifications") {
                        Task {
                            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                            await readStatus()
                        }
                    }
                    .accessibilityIdentifier("notifications.allow")
                } footer: {
                    Text("iOS asks first. Thingforge also asks when you start your first print.")
                }
            }
            Section {
                ForEach(PrintNotificationKind.allCases) { SettingsNotificationToggle(kind: $0, allowed: allowed) }
            } footer: {
                Text("Sent by this iPhone or iPad while Thingforge is open or was just in use. With Thingforge closed, iOS stops it from listening to the printer.")
            }
            Section {
                Toggle(isOn: $liveActivity) {
                    SettingsTileLabel("Live Activity", line: "The print on the Lock Screen and in the Dynamic Island.",
                                      systemImage: "platter.filled.bottom.iphone", color: .green)
                }
                .accessibilityIdentifier("notifications.live-activity")
            } footer: {
                Text("Starts with the next print. Live Activities can also be turned off for Thingforge in iOS Settings.")
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task { await readStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await readStatus() } }
        }
    }

    private var allowed: Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }

    private func readStatus() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
