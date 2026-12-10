// SPDX-License-Identifier: AGPL-3.0-only
import Testing
@testable import Forge

@Test func sectionsAreDistinct() {
    let all: Set<RootView.Section> = [.discover, .create, .projects, .printer, .search]
    #expect(all.count == 5)
}
