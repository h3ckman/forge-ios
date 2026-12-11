// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import SwiftUI

/// Settings › About › Licenses: third-party code and models shipped with or downloaded by
/// Forge, each with its full licence text (forge D-23).
struct LicensesView: View {
    private let notices = ThirdPartyNotice.localModel

    var body: some View {
        List {
            Section {
                ForEach(notices) { notice in
                    NavigationLink {
                        ScrollView {
                            Text(notice.text)
                                .font(.footnote.monospaced())
                                .textSelection(.enabled)
                                .padding()
                        }
                        .navigationTitle(notice.name)
                    } label: {
                        LabeledContent(notice.name, value: notice.licence)
                    }
                }
            } header: {
                Text("On-device AI")
            } footer: {
                Text("Forge's on-device model runs with llama.cpp. The model file is downloaded separately and keeps its own licence.")
            }
        }
        .navigationTitle("Licenses")
    }
}
