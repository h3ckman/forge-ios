// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import SwiftUI

// Create's home (C1) at each layout class and an accessibility size (SWIFTUI-3): a first visit,
// a draft in progress, generators built, AI off, and Describe It.

extension BuiltGenerators {
    /// Three made-up generators, for previews.
    static let sampleData = BuiltGenerators(items: [
        GeneratorShelfItem(id: "name-keychain", name: "Name Keychain", summary: "A tag with a name and a ring", thumbnail: nil,
                           art: .from(.patterns, seed: 4, color: .orange)),
        GeneratorShelfItem(id: "name-plate", name: "Name Plate", summary: "A desk sign that stands on its own", thumbnail: nil,
                           art: .from(.patterns, seed: 7, color: .teal)),
        GeneratorShelfItem(id: "fit-test", name: "Fit Test", summary: "Pegs and holes to tune a fit", thumbnail: nil,
                           art: .from(.printing, seed: 2, color: .green)),
    ])
}

private struct CreateHomePreview: View {
    var layout: WorkspaceLayout = .compact
    var flow = CreateFlow()
    var generators = false
    var aiOn = true

    var body: some View {
        CreateHomeView(keptPlates: KeptPlates(folder: URL.temporaryDirectory.appending(path: "PreviewPlates")), showingSettings: .constant(false),
                       flow: flow)
            .environment(\.generatorShelf, generators ? BuiltGenerators.sampleData : BuiltGenerators.none)
            .environment(\.openGenerator, generators ? OpenGeneratorAction { _, _ in } : nil)
            .environment(\.aiServices, aiOn ? AIServices() : nil)
            .environment(AppRouter.shared)
            .environment(ProjectsStore.shared)
            .environment(\.workspaceLayout, layout)
            .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }
}

#Preview("Home · first visit") { CreateHomePreview() }
#Preview("Home · draft") { CreateHomePreview(flow: CreateFlow(session: .sample())) }
#Preview("Home · generators") { CreateHomePreview(generators: true) }
#Preview("Home · AI off") { CreateHomePreview(aiOn: false) }
#Preview("Home · medium") { CreateHomePreview(layout: .medium, flow: CreateFlow(session: .sample())) }
#Preview("Home · expanded") { CreateHomePreview(layout: .expanded, generators: true) }
#Preview("Home · large") { CreateHomePreview(layout: .large, flow: CreateFlow(session: .sample()), generators: true) }
#Preview("Home · AX5") { CreateHomePreview(flow: CreateFlow(session: .sample())).dynamicTypeSize(.accessibility5) }
#Preview("Home · landscape", traits: .landscapeLeft) { CreateHomePreview() }

#Preview("Describe It") {
    Color.clear.sheet(isPresented: .constant(true)) {
        DescribeItSheetView(session: CaptureSession(), providerName: "Apple Intelligence") { _ in }
    }
}

#Preview("Describe It · AX5") {
    Color.clear.sheet(isPresented: .constant(true)) {
        DescribeItSheetView(session: CaptureSession(), providerName: "Claude") { _ in }
    }
    .dynamicTypeSize(.accessibility5)
}
#endif
