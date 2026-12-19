// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import Testing
@testable import Forge

/// Every shared category has its own tile look, and the look never changes from launch to launch.
@Suite("Category look")
struct CategoryLookTests {
    @Test func everyBundledCategoryHasItsOwnLook() throws {
        let categories = try CatalogContent.bundled().categories
        #expect(!categories.isEmpty)
        let fallback = CategoryLook.look("no-such-category")
        for category in categories {
            let look = CategoryLook.look(category.id)
            #expect(look.systemImage != fallback.systemImage, "\(category.id) has no symbol of its own")
            #expect(look.art.motif != fallback.art.motif, "\(category.id) has no art of its own")
        }
    }

    @Test func unknownIdsGetTheDefault() {
        let look = CategoryLook.look("something-new")
        #expect(look.systemImage == "square.grid.2x2")
        #expect(look.art.motif == .gyroid)
        #expect(look.art.color == .graphite)
    }

    @Test func theTableMatchesTheSpec() {
        #expect(CategoryLook.look("toys-and-games").systemImage == "gamecontroller")
        #expect(CategoryLook.look("toys-and-games").art.motif == .dice)
        #expect(CategoryLook.look("toys-and-games").art.color == .purple)
        #expect(CategoryLook.look("calibration").art.color == .orange)
    }

    @Test func theSeedIsAStableFNV1a() {
        // FNV-1a of the empty string is the offset basis; of "a" a known constant.
        #expect(CategoryLook.seed("") == 0xcbf2_9ce4_8422_2325)
        #expect(CategoryLook.seed("a") == 0xaf63_dc4c_8601_ec8c)
        #expect(CategoryLook.look("art").art.seed == CategoryLook.seed("art"))
    }
}
