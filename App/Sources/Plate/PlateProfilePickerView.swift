// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// One of the engine's profile lists (printer profiles, processes or filaments), a page of the
/// inspector: an inline picker grouped by vendor, with the full names a menu would cut short,
/// and a search field. Choosing one goes back.
struct PlateProfilePickerView: View {
    let title: Text
    let choices: [ProfileChoice]
    @Binding var selection: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Picker(selection: $selection) {
                ForEach(groups, id: \.vendor) { group in
                    Section {
                        ForEach(group.choices) { choice in
                            Text(choice.name).tag(choice.id)
                        }
                    } header: {
                        if groups.count > 1 { Text(group.vendor) }
                    }
                }
            } label: {
                title
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        .overlay {
            if groups.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .onChange(of: selection) { dismiss() }
    }

    private var groups: [(vendor: String, choices: [ProfileChoice])] {
        let matching = query.isEmpty ? choices : choices.filter { $0.name.localizedStandardContains(query) }
        var order: [String] = []
        var byVendor: [String: [ProfileChoice]] = [:]
        for choice in matching {
            let vendor = choice.vendor ?? ""
            if byVendor[vendor] == nil { order.append(vendor) }
            byVendor[vendor, default: []].append(choice)
        }
        return order.map { ($0, byVendor[$0] ?? []) }
    }
}
