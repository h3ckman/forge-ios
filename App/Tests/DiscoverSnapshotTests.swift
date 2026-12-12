// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ProjectFormat
import SwiftUI
import Testing
import UIKit
import ForgeUI
@testable import Forge

/// Discover at every layout class (forge D-25, D-33): the home, an Original's page with its
/// sizes, a Featured model's page with a printer to fit against, and Saved when empty.
/// Pictures stay placeholders so nothing depends on the network. References are
/// `Snapshots/discover-*.png`.
@Suite("Discover snapshots", .serialized) @MainActor
struct DiscoverSnapshotTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        let regular: Bool
        var layout: WorkspaceLayout
        var accessibilityText = false
        var dark = false
        var testDescription: String { name }
    }

    nonisolated static let cases: [Case] = [
        Case(name: "compact", size: CGSize(width: 393, height: 852), regular: false, layout: .compact),
        Case(name: "medium", size: CGSize(width: 744, height: 1133), regular: true, layout: .medium),
        Case(name: "expanded", size: CGSize(width: 1180, height: 820), regular: true, layout: .expanded),
        Case(name: "large", size: CGSize(width: 1366, height: 1024), regular: true, layout: .large),
        Case(name: "compact-ax", size: CGSize(width: 393, height: 852), regular: false, layout: .compact, accessibilityText: true),
        Case(name: "compact-dark", size: CGSize(width: 393, height: 852), regular: false, layout: .compact, dark: true),
    ]

    private func model(printer: Bool = false) async -> DiscoverModel {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.loadsImages = false
        if printer { model.bedOverride = ("Ender-3 Pro", Dimensions(x: 220, y: 220, z: 250)) }
        await model.load()
        return model
    }

    private func snapshot(_ view: some View, _ c: Case, _ name: String) async throws {
        let view = view
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular, dark: c.dark)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: "discover-\(name)-\(c.name)")
    }

    @Test("The home", arguments: cases)
    func home(_ c: Case) async throws {
        let model = await model()
        try await snapshot(NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }, c, "home")
    }

    @Test("An Original's page", arguments: cases)
    func original(_ c: Case) async throws {
        let model = await model()
        let spacer = try #require(model.content?.originals.first { $0.id.key == "round-spacer" })
        try await snapshot(NavigationStack { CatalogItemView(item: spacer, model: model) }, c, "original")
    }

    @Test("A Featured model's page with a printer", arguments: cases)
    func featured(_ c: Case) async throws {
        let model = await model(printer: true)
        let jwst = try #require(model.content?.featured.items.first { $0.id.key == "nasa-jwst" })
        try await snapshot(NavigationStack { CatalogItemView(item: jwst, model: model) }, c, "featured")
    }

    @Test("Saved, empty", arguments: [cases[0], cases[2]])
    func savedEmpty(_ c: Case) async throws {
        let model = await model()
        try await snapshot(NavigationStack { CatalogListView(title: "Saved", source: .saved, query: CatalogQuery(), model: model) }, c, "saved-empty")
    }
}

@Suite("Discover") @MainActor
struct DiscoverTests {
    @Test func homeHasStoriesRowsAndCategories() async throws {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        await model.load()
        guard case .loaded(let home) = model.home else { Issue.record("not loaded"); return }
        #expect(!home.stories.isEmpty)
        #expect(home.sections.contains { $0.source == .originals })
        #expect(model.categories.contains { $0.id == "calibration" })
    }

    @Test func savingTogglesAndShowsInSaved() async throws {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        await model.load()
        let cube = try #require(model.content?.originals.first)
        await model.toggleSaved(cube)
        #expect(model.isSaved(cube))
        await model.toggleSaved(cube)
        #expect(!model.isSaved(cube))
    }

    @Test func shapesBecomePlateObjectsCenteredOnTheirBounds() throws {
        let cube = try #require(try CatalogContent.bundled().originals.first { $0.id.key == "calibration-cube" })
        let recipe = try #require(cube.shape)
        let objects = CatalogActions.objects(for: recipe, values: ["width": 30], name: "Cube")
        let bounds = try #require(objects.first?.mesh.bounds)
        #expect(abs(bounds.size.x - 30) < 0.001 && abs(bounds.size.z - 20) < 0.001)
        #expect(abs(bounds.center.z) < 0.001)
    }

    @Test func searchFindsCatalogueAndProjectsBySource() async {
        let project = Project(url: URL(fileURLWithPath: "/tmp/Spacer test"), name: "Spacer test", files: [], isForgeProject: true)
        let model = DiscoverModel(savedFile: nil, projects: { [project] })
        let results = await model.catalog.search.search(CatalogQuery(text: "spacer"))
        #expect(results.groups.map(\.id) == [.originals, .recent])
        #expect(results.groups.first?.items.first?.id.key == "round-spacer")
        #expect(SearchView.explain(.needsSignIn, source: CatalogSource(id: "mmf", name: "MyMiniFactory", kind: .site)).contains("MyMiniFactory"))
    }

    @Test func fitUsesTheSelectedBed() {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.bedOverride = ("Mini", Dimensions(x: 180, y: 180, z: 180))
        #expect(model.fit(Dimensions(x: 189.9, y: 117.3, z: 108.5)) == .tooBig)
        #expect(model.fit(Dimensions(x: 100, y: 100, z: 100)) == .fits)
    }
}
