// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import ForgeUI

@Test(arguments: CardSize.allCases)
func cardColumnsWidenAtTheAccessibilitySizes(_ size: CardSize) {
    #expect(size.minimumWidth(for: .large) == size.minimumWidth)
    #expect(size.minimumWidth(for: .xxxLarge) == size.minimumWidth)
    #expect(size.minimumWidth(for: .accessibility1) == size.minimumWidth * 2)
    #expect(size.minimumWidth(for: .accessibility5) == size.minimumWidth * 2)
}
