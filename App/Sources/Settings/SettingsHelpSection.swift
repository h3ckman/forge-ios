// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Settings › Help: tips on or off and from the start again, the help pages, the welcome, and
/// the problem reports with how many are new.
struct SettingsHelpSection: View {
    let showWelcome: () -> Void
    @AppStorage(TipsSetting.key) private var showsTips = true
    @State private var tipsReset = false
    @Environment(ProblemReports.self) private var problems

    var body: some View {
        Section {
            Toggle(isOn: $showsTips) {
                SettingsTileLabel("Show Tips", line: "Tips appear once, when they're useful. What they react to stays on this device.",
                                  systemImage: "lightbulb.fill", color: .yellow)
            }
            .onChange(of: showsTips) { _, on in TipsSetting.isOn = on }
            .accessibilityIdentifier("settings.tips")
            Button("Reset Tips") {
                Task {
                    await TipsSetting.resetAll()
                    tipsReset = true
                }
            }
            .disabled(!showsTips)
            .accessibilityIdentifier("settings.reset-tips")
            NavigationLink(value: SettingsRoute.helpPages) {
                IconTileRow(Text("Help Pages"), systemImage: "book.fill", color: .blue)
            }
            .accessibilityIdentifier("settings.help-pages")
            Button(action: showWelcome) {
                IconTileRow(Text("Welcome to Thingforge"), systemImage: "hand.wave.fill", color: .orange)
            }
            .tint(.primary)
            .accessibilityIdentifier("settings.welcome")
            NavigationLink(value: SettingsRoute.problemReports) {
                IconTileRow(Text("Problem Reports"), value: problems.unseenCount > 0 ? Text(problems.unseenCount, format: .number) : nil,
                            systemImage: "exclamationmark.bubble.fill", color: .gray)
            }
            .accessibilityIdentifier("settings.problem-reports")
        } header: {
            Text("Help")
        }
        .alert("Tips Reset", isPresented: $tipsReset) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Tips appear again when they're useful.")
        }
    }
}
