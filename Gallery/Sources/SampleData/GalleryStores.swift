// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The stores and switches `GalleryApp` and `GalleryRoot` put in the environment, for previews:
/// `#Preview(traits: .galleryStores)`. They remember into a defaults suite of their own, so a
/// preview never reads or changes the Gallery's saved settings.
struct GalleryStores: PreviewModifier {
    @MainActor struct Context {
        let settings: GallerySettings
        let library: GalleryLibrary
        let developer = DeveloperOptions()
        let typeLab = TypeLab()
        let tryIt: TryItPreference
        let router = GalleryRouter()
        let pageControls = PageControls()
        let search = SearchState()
    }

    @MainActor static func makeSharedContext() async throws -> Context {
        let defaults = UserDefaults(suiteName: "gallery.preview.\(UUID().uuidString)")!
        return Context(settings: GallerySettings(defaults: defaults), library: GalleryLibrary(defaults: defaults),
                       tryIt: TryItPreference(defaults: defaults))
    }

    func body(content: Content, context: Context) -> some View {
        content
            .environment(context.router)
            .environment(context.pageControls)
            .environment(context.search)
            .environment(context.settings)
            .environment(context.library)
            .environment(context.developer)
            .environment(context.typeLab)
            .environment(context.tryIt)
            .environment(\.screenRenderer, .shared)
            .typeLab(context.typeLab)
            .galleryEnvironment(context.settings)
    }
}

extension PreviewTrait where T == Preview.ViewTraits {
    /// Every store the Gallery's views read, in memory.
    @MainActor static var galleryStores: Self { .modifier(GalleryStores()) }
}
