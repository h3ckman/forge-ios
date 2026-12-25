// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Settings › About › Licenses › one of its long groups, such as the Rust libraries, searchable.
struct SettingsLicenseGroupView: View {
    let group: LicenseGroup
    let licenses: LicensesModel
    @State private var query = ""

    private var notices: [LicenseNotice] {
        guard let catalog = licenses.catalog else { return [] }
        return (query.isEmpty ? catalog.notices : catalog.notices(matching: query)).filter { $0.group == group }
    }

    var body: some View {
        List {
            Section {
                ForEach(notices) { SettingsLicenseRow(notice: $0) }
            } footer: {
                if query.isEmpty { group.pageFooter }
            }
        }
        .overlay {
            if notices.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Name or License"))
        .navigationTitle(group.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
