// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import UserNotifications

/// Settings › Notifications: each kind of print notification on or off, and where to allow
/// them if iOS has them off. Until iOS allows them, the switches show off and can't be
/// changed: nothing would arrive, whatever they said.
struct NotificationSettingsView: View {
    @State private var status: UNAuthorizationStatus?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            switch status {
            case .denied:
                Section {
                    Button("Allow Notifications in Settings") { openSettings() }
                } footer: {
                    Text("Notifications for Forge are off in iOS Settings. Turn them on there to choose which ones you get.")
                }
            case .notDetermined:
                Section {
                    Button("Allow Notifications") {
                        Task {
                            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                            await readStatus()
                        }
                    }
                } footer: {
                    Text("iOS asks first. Forge also asks when you start your first print.")
                }
            default:
                EmptyView()
            }
            Section {
                ForEach(PrintNotificationKind.allCases) { KindToggle(kind: $0, allowed: allowed) }
            } footer: {
                Text("Sent by this iPhone or iPad while Forge is open or was just in use. With Forge closed, iOS stops it from listening to the printer.")
            }
        }
        .navigationTitle("Notifications")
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

private struct KindToggle: View {
    let kind: PrintNotificationKind
    let allowed: Bool
    @AppStorage private var isOn: Bool

    init(kind: PrintNotificationKind, allowed: Bool) {
        self.kind = kind
        self.allowed = allowed
        _isOn = AppStorage(wrappedValue: true, kind.settingKey)
    }

    var body: some View {
        Toggle(isOn: Binding(get: { allowed && isOn }, set: { isOn = $0 })) {
            Text(kind.title)
            if kind.isTimeSensitive {
                Text("Time sensitive").font(.caption).foregroundStyle(.secondary)
            }
        }
        .disabled(!allowed)
    }
}

#if DEBUG
#Preview("Notifications") { NavigationStack { NotificationSettingsView() } }
#Preview("Notifications · AX text") { NavigationStack { NotificationSettingsView() }.dynamicTypeSize(.accessibility3) }
#endif
