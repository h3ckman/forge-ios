// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// One of the engine's profile lists (printer profiles, processes or filaments), a page of the
/// inspector: an inline picker grouped by vendor, with the full names a menu would cut short,
/// and a search field. Choosing one goes back. While the plate asks which printer a saved one is, a
/// note says so and the likeliest come first.
struct PlateProfilePickerView: View {
    let title: Text
    let choices: [ProfileChoice]
    /// Some of `choices`, to list first.
    var suggestions: [ProfileChoice] = []
    var note: Text?
    /// Nil until one is chosen.
    @Binding var selection: String?
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            if let note, query.isEmpty {
                Section { note }
            }
            Picker(selection: $selection) {
                if !suggested.isEmpty {
                    Section {
                        ForEach(suggested) { choice in
                            Text(choice.name).tag(Optional(choice.id))
                        }
                    } header: {
                        Text("Same Model", tableName: "Plate", comment: "Plate: section of the slicer's printers of the saved printer's model")
                    }
                }
                ForEach(groups, id: \.vendor) { group in
                    Section {
                        ForEach(group.choices) { choice in
                            Text(choice.name).tag(Optional(choice.id))
                        }
                    } header: {
                        if groups.count > 1 || !suggested.isEmpty { Text(group.vendor) }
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
            if groups.isEmpty, suggested.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .onChange(of: selection) { dismiss() }
    }

    private var suggested: [ProfileChoice] { matching(suggestions) }

    private func matching(_ choices: [ProfileChoice]) -> [ProfileChoice] {
        query.isEmpty ? choices : choices.filter { $0.name.localizedStandardContains(query) }
    }

    private var groups: [(vendor: String, choices: [ProfileChoice])] {
        let matching = matching(choices.filter { !suggestions.contains($0) })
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
