// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Every connected source as one catalogue: the home's stories and rows, categories across
/// sources, an item by id, and federated search. Sources join by being in `providers`; the
/// order there is the order on the home and in results.
public struct Catalog: Sendable {
    public var providers: [any CatalogProvider]
    public var search: FederatedSearch

    public init(providers: [any CatalogProvider], filter: CatalogContentFilter = .init(), timeout: Duration = .seconds(10)) {
        self.providers = providers
        search = FederatedSearch(providers: providers, filter: filter, timeout: timeout)
    }

    public func provider(for source: CatalogSourceID) -> (any CatalogProvider)? {
        providers.first { $0.source.id == source }
    }

    public var sources: [CatalogSource] { providers.map(\.source) }

    /// Every provider's home together. A source that fails is left out rather than failing
    /// the home; `failures` says which.
    public func home() async -> (home: CatalogHome, failures: [CatalogSourceID: CatalogError]) {
        let filter = search.filter, timeout = search.timeout
        let answers = await withTaskGroup(of: (Int, Result<CatalogHome, CatalogError>).self) { group in
            for (index, provider) in providers.enumerated() where provider.capabilities.contains(.home) {
                group.addTask {
                    switch await provider.status {
                    case .ready: break
                    case .needsSignIn: return (index, .failure(.needsSignIn))
                    case .unavailable(let reason): return (index, .failure(.unavailable(reason)))
                    }
                    do { return (index, .success(try await withTimeout(timeout) { try await provider.home() })) }
                    catch let error as CatalogError { return (index, .failure(error)) }
                    catch { return (index, .failure(.unavailable(String(describing: error)))) }
                }
            }
            var all: [(Int, Result<CatalogHome, CatalogError>)] = []
            for await answer in group { all.append(answer) }
            return all.sorted { $0.0 < $1.0 }
        }
        var home = CatalogHome()
        var failures: [CatalogSourceID: CatalogError] = [:]
        for (index, answer) in answers {
            switch answer {
            case .success(let part):
                home.stories += part.stories.filter { filter.allows($0.item) }
                home.sections += part.sections.map { section in
                    var section = section
                    section.items = section.items.filter(filter.allows)
                    return section
                }.filter { !$0.items.isEmpty }
            case .failure(let error):
                failures[providers[index].source.id] = error
            }
        }
        return (home, failures)
    }

    /// Categories any source has items in, each once, with the sources that have it.
    public func categories() async -> [(category: CatalogCategory, sources: [CatalogSourceID])] {
        var order: [CatalogCategory] = []
        var sources: [String: [CatalogSourceID]] = [:]
        for provider in providers where provider.capabilities.contains(.browse) {
            guard let categories = try? await provider.categories() else { continue }
            for category in categories {
                if sources[category.id] == nil { order.append(category) }
                sources[category.id, default: []].append(provider.source.id)
            }
        }
        return order.map { ($0, sources[$0.id] ?? []) }
    }

    public func item(_ id: CatalogItem.ID) async throws -> CatalogItem {
        guard let provider = provider(for: id.source) else { throw CatalogError.notFound }
        return try await provider.item(id.key)
    }
}
