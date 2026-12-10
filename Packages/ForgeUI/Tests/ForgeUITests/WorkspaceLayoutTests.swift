// SPDX-License-Identifier: AGPL-3.0-only
import Testing
@testable import ForgeUI

@Test(arguments: [(390.0, WorkspaceLayout.compact), (599.0, .compact), (600.0, .medium), (744.0, .medium),
                  (840.0, .expanded), (1180.0, .expanded), (1200.0, .large), (1366.0, .large)])
func layoutClass(width: Double, expected: WorkspaceLayout) {
    #expect(WorkspaceLayout(width: width) == expected)
}

@Test func compactHeight() {
    #expect(WorkspaceLayout.isCompactHeight(390))
    #expect(!WorkspaceLayout.isCompactHeight(844))
}
