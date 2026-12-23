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
                SettingsLicenseLinkRow(name: Text(verbatim: "OrcaSlicer"), licence: "AGPL-3.0", url: SlicerKitRelease.orcaNotice)
                SettingsLicenseLinkRow(name: Text(verbatim: "SlicerKit"), licence: "MPL-2.0", url: SlicerKitRelease.license)
            } header: {
                Text("Slicing")
            } footer: {
                Text("Thingforge slices with OrcaSlicer's engine through SlicerKit, and its printer, process and filament profiles come from OrcaSlicer. OrcaSlicer's notice lists the libraries its engine includes and their licenses.")
            }
            Section {
                SettingsLicenseLinkRow(name: Text(verbatim: "Sampo3D"), licence: "MPL-2.0", url: URL(string: "https://github.com/h3ckman/sampo-3d/blob/main/LICENSE")!)
            } header: {
                Text("3D Library")
            } footer: {
                Text("Sampo3D draws the plate and makes the parts generators build.")
            }
            Section {
                NavigationLink(value: SettingsRoute.generatorFonts) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text("Generator Fonts")
                        Text("^[\(SettingsGeneratorFontsView.fonts.count) font](inflect: true) · \(SettingsGeneratorFontsView.licenses)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                SettingsLicenseLinkRow(name: Text(verbatim: "Meter (ChimeHQ)"), licence: "BSD 3-Clause", url: URL(string: "https://github.com/ChimeHQ/Meter/blob/main/LICENSE")!)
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
