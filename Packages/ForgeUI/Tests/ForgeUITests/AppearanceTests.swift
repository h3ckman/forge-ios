// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
@testable import ForgeUI

@Test func systemAppearanceIsTheAppsOwn() {
    #expect(AppAppearance.system.accent == nil)
    #expect(AppAppearance.system.colorScheme == nil)
    #expect(AppAppearance() == .system)
}

@Test func appearancesCompareByTheirValues() {
    #expect(AppAppearance(accent: .blue, colorScheme: .dark) == AppAppearance(accent: .blue, colorScheme: .dark))
    #expect(AppAppearance(accent: .blue) != AppAppearance(accent: .orange))
    #expect(AppAppearance(colorScheme: .light) != AppAppearance(colorScheme: .dark))
    #expect(AppAppearance(accent: .blue) != .system)
}

@Test func theAccentColorDefaultsToTheAsset() {
    #expect(EnvironmentValues().tintColor == .assetAccent)
}
