// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Settings › About › Licenses: what Thingforge ships or downloads, each with its full license text
/// from the app itself, so the page works offline (forge D-23, D-73). Long groups open a page of
/// their own; search looks through all of them.
struct SettingsLicensesView: View {
    let licenses: LicensesModel
    @State private var query: String

    /// - Parameter query: What the search field starts with.
    init(licenses: LicensesModel, query: String = "") {
        self.licenses = licenses
        _query = State(initialValue: query)
    }

    var body: some View {
        content
            .navigationTitle("Licenses")
            .navigationBarTitleDisplayMode(.inline)
            .task { await licenses.load() }
    }

    @ViewBuilder private var content: some View {
        switch licenses.phase {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("Licenses Can't Be Shown", systemImage: "exclamationmark.triangle")
            } description: {
                Text(verbatim: message)
            } actions: {
                Button("Try Again") { Task { await licenses.load() } }
            }
        case .loaded(let catalog):
            List {
                if query.isEmpty { groups(catalog) } else { results(catalog) }
            }
            .overlay {
                if !query.isEmpty && catalog.failures.isEmpty && catalog.notices(matching: query).isEmpty { ContentUnavailableView.search(text: query) }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Name or License"))
        }
    }

    // MARK: The groups

    @ViewBuilder private func groups(_ catalog: LicenseCatalog) -> some View {
        Section {
            rows(catalog.notices(in: .thingforge))
        } footer: {
            Text("Thingforge is open source. Settings › Source Code opens the code this build was made from.")
        }
        Section {
            rows(catalog.notices(in: .onDeviceAI))
            page(.aiLibraries, in: catalog)
        } header: {
            LicenseGroup.onDeviceAI.title
        } footer: {
            Text("Thingforge's on-device model runs with llama.cpp. The model file is downloaded separately and keeps its own license.")
        }
        Section {
            rows(catalog.notices(in: .slicing))
            page(.orcaSlicerLibraries, in: catalog)
            page(.prusaSlicerLibraries, in: catalog)
            failure(.slicerKit, in: catalog)
        } header: {
            LicenseGroup.slicing.title
        } footer: {
            Text("Thingforge slices with OrcaSlicer's and PrusaSlicer's engines through SlicerKit. Each brings its own printer, process and filament profiles.")
        }
        Section {
            rows(catalog.notices(in: .library3D))
            page(.rustLibraries, in: catalog)
            page(.fonts, in: catalog)
            failure(.sampo3D, in: catalog)
        } header: {
            LicenseGroup.library3D.title
        } footer: {
            Text("Sampo3D draws the plate and makes the parts generators build.")
        }
        Section {
            ForEach(catalog.testData) { item in
                LabeledContent {
                    Text(verbatim: item.license)
                } label: {
                    Text(verbatim: item.name)
                }
            }
        } header: {
            Text("Test Data")
        } footer: {
            Text("Sample MetricKit reports from Meter check how Thingforge reads problem reports. They're used in Thingforge's tests and aren't part of the app.")
        }
    }

    private func rows(_ notices: [LicenseNotice]) -> some View {
        ForEach(notices) { SettingsLicenseRow(notice: $0) }
    }

    /// A group's own page, with how many things it holds; nothing when its package couldn't be read,
    /// which `failure` says.
    @ViewBuilder private func page(_ group: LicenseGroup, in catalog: LicenseCatalog) -> some View {
        let count = catalog.notices(in: group).count
        if count > 0 {
            NavigationLink(value: SettingsRoute.licenseGroup(group)) {
                LabeledContent { Text(count, format: .number) } label: { group.title }
            }
        }
    }

    private func failure(_ origin: LicenseNotice.Origin, in catalog: LicenseCatalog) -> some View {
        ForEach(catalog.failures.filter { $0.origin == origin }, id: \.origin) { failure in
            Label {
                Text("The licenses of what \(failure.package) includes can't be shown.")
                Text(verbatim: failure.message)
            } icon: {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Search

    /// What the search finds, and below it each package it couldn't look through.
    @ViewBuilder private func results(_ catalog: LicenseCatalog) -> some View {
        let notices = catalog.notices(matching: query)
        ForEach(LicenseGroup.allCases, id: \.self) { group in
            let found = notices.filter { $0.group == group }
            if !found.isEmpty {
                Section { rows(found) } header: { group.title }
            }
        }
        if !catalog.failures.isEmpty {
            if notices.isEmpty {
                Section { ContentUnavailableView.search(text: query) }.listRowBackground(Color.clear)
            }
            Section { ForEach(catalog.failures, id: \.origin) { failure($0.origin, in: catalog) } }
        }
    }
}
