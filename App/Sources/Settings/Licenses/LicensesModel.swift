// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation

/// Settings › Licenses' content, read once, off the main actor.
@MainActor @Observable final class LicensesModel {
    enum Phase {
        case loading
        case loaded(LicenseCatalog)
        case failed(String)
    }

    private(set) var phase: Phase = .loading

    init() {}
    init(catalog: LicenseCatalog) { phase = .loaded(catalog) }

    var catalog: LicenseCatalog? {
        if case .loaded(let catalog) = phase { catalog } else { nil }
    }

    func load() async {
        guard catalog == nil else { return }
        do {
            phase = .loaded(try await Self.read())
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    @concurrent private nonisolated static func read() async throws -> LicenseCatalog {
        try LicenseCatalog(list: .bundled(), packages: LicensePackage.linked, source: .current)
    }
}
