// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import ForgeUI

/// Every name the kit hands out as a `LocalizedStringResource` looks itself up in ForgeUI's own
/// catalog: a bare literal would look in the app's.
@Test(arguments: kitResources)
func kitNamesComeFromTheKitsCatalog(_ resource: LocalizedStringResource) {
    guard case .atURL(let url) = resource.bundle else {
        Issue.record("\(resource.key) looks up \(resource.bundle)")
        return
    }
    #expect(url == Bundle.module.bundleURL, "\(resource.key)")
}

private let kitResources: [LocalizedStringResource] =
    CardSize.allCases.map(\.name) + CardEdge.allCases.map(\.name) + CollectionLayout.allCases.map(\.name)
    + CameraSource.allCases.map(\.name) + CameraState.allCases.flatMap { [$0.title, $0.message] + [$0.actionTitle].compactMap { $0 } }
    + OverlayTreatment.allCases.map(\.name) + OverlayMedia.allCases.map(\.name)
    + ArtCategory.allCases.flatMap { [$0.name, $0.summary] } + ArtMotif.allCases.map(\.name)
    + IdentityColor.allCases.map(\.name) + PersonalTouch.symbols.map(PersonalTouch.symbolName) + [PersonalTouch.symbolName("")]
    + PersonalTouch.presets.map(\.name)
    + PrintKnobs.Technique.allCases.map(\.name) + PrintKnobs.Order.allCases.map(\.name)
    + PrintKnobs.Easing.allCases.map(\.name) + PrintKnobs.Ending.allCases.map(\.name)
