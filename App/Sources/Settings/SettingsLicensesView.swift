// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import ForgeUI
import SwiftUI

/// Settings › About › Licenses: third-party code and models shipped with or downloaded by
/// Thingforge, each with its full license text (forge D-23).
struct SettingsLicensesView: View {
    private let notices = ThirdPartyNotice.localModel

    var body: some View {
        List {
            Section {
                ForEach(notices) { notice in
                    NavigationLink(value: SettingsRoute.license(notice)) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(notice.name)
                            Text(notice.licence).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("On-Device AI")
            } footer: {
                Text("Thingforge's on-device model runs with llama.cpp. The model file is downloaded separately and keeps its own license.")
            }
            Section {
                Link(destination: URL(string: "https://github.com/ChimeHQ/Meter/blob/main/LICENSE")!) {
                    LabeledContent {
                        Image(systemName: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    } label: {
                        Text(verbatim: "Meter (ChimeHQ)")
                        Text(verbatim: "BSD 3-Clause")
                    }
                }
            } header: {
                Text("Test Data")
            } footer: {
                Text("Sample MetricKit reports from Meter check how Thingforge reads problem reports. They're used in Thingforge's tests and aren't part of the app.")
            }
        }
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}
